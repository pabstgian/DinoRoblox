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
	Für Secret gilt eine eigene Zeitgrenze, sonst Settings.maxShowSeconds.

	Reveal.init(screenParent, ctrl)   einmal
	Reveal.push(result)               Ergebnis anzeigen (Auto Open unter Settings.autoBigRevealFromOrder:
	                                  nur Liste, Rückgabe false)
	Reveal.skip(), primaryAction(), secondaryAction(), isVisible(), setPaused(bool), closeAll()

	16.12.2026 (Wunsch des Nutzers, "wenn man weiter drückt, öffnet es das nächste Ei"): Leertaste/Enter/Controller A
	überspringen bzw. schliessen nur noch, sie kaufen nie. "Nochmal öffnen" geht nur per Klick auf den Knopf und erst
	Settings.againArmSeconds nach dem Ende der Show und nach dem letzten Weiter-/Überspringen-Druck (der Knopf liegt
	dort, wo vorher "Überspringen" war). Controller: vorgewählt ist "Weiter".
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
local VariantBackdrop = require(script.Parent:WaitForChild("VariantBackdrop") :: ModuleScript)

local C = Settings.colors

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
--- 16.12.2026: os.clock(), ab dem "Nochmal öffnen" einen Klick annimmt (siehe Kopf).
local againArmedAt = 0
--- 22.12.2026 (Nutzer: "schnell nacheinander und es geht einfach nicht mehr"): nur noch diese kurze Sperre. Danach zählt
--- jeder Klick, auch in einer schnellen Serie (früher kam man damit nie durch).
--- Klick während des Kauf-Abstands: dieser Auftrag wird gekauft, sobald der Knopf wieder frei ist.
local againWanted: any = nil

local function noteAdvanceInput()
	againArmedAt = math.max(againArmedAt, os.clock() + Settings.againArmSeconds)
end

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

--- 15.12.2026 (Wunsch des Nutzers, ersetzt "ab Legendär gar nicht überspringen"): Das Öffnen des Eis lässt sich
--- immer überspringen. Hat ein Dino ab Episch eine Variante, läuft danach das Drehen (Varianten-Verwandlung) trotzdem,
--- und das lässt sich nicht überspringen. Andere Karten im selben Ei-Paket werden beim Überspringen sofort aufgedeckt.
local PROTECT_FROM_ORDER = 4 -- Episch (Config/Rarities)
--- 15.12.2026 (Wunsch des Nutzers): Varianten ab Shadow (Shadow, Neon, Galaxy; Config/Variants order >= 4) zeigen
--- das Drehen bei JEDER Seltenheit, auch beim Mehrfach-Öffnen als grosse Show.
--- 19.12.2026 (Wunsch des Nutzers): auch Rainbow (order 3), damit sein Hintergrund immer zu sehen ist. Vorher 4.
local FORCE_VARIANT_FROM_ORDER = 3
local variantsConfig: any = require(ReplicatedStorage.Shared.Config.Variants)
local function forcedVariant(card: any): boolean
	if type(card) ~= "table" or type(card.variant) ~= "string" or card.variant == "None" then
		return false
	end
	local def = variantsConfig.get(card.variant)
	return def ~= nil and (tonumber(def.order) or 0) >= FORCE_VARIANT_FROM_ORDER
end
--- 15.12.2026 (Nutzer: Legendär ohne Variante liess sich ganz überspringen): ab Episch IMMER geschützt, auch ohne
--- Variante. Überspringen kürzt dann nur das Öffnen des Eis; das Drehen (EggShow.morph) muss man anschauen.
local function isProtected(card: any): boolean
	if type(card) ~= "table" then
		return false
	end
	-- 15.12.2026 (Wunsch des Nutzers): Episch OHNE Variante ganz überspringbar; Episch MIT Variante geschützt,
	-- ab Legendär immer (dazu fullyLocked unten), Shadow/Neon/Galaxy bei jeder Seltenheit.
	local order = orderOf(card)
	local hasVariant = type(card.variant) == "string" and card.variant ~= "None" and card.variant ~= ""
	return order > PROTECT_FROM_ORDER or (order == PROTECT_FROM_ORDER and hasVariant) or forcedVariant(card)
end

--- 15.12.2026 (Wunsch des Nutzers): ab Legendär (Legendär, Mythisch, Secret) lässt sich die GANZE Show nicht
--- überspringen, auch das Aufknacken des Eis nicht. Episch: Ei überspringbar, Drehen nicht (isProtected).
--- Pause/Schliessen vom Spiel (Reveal.skip(true)) und die Sicherheitsgrenze maxShowSeconds wirken weiter.
local FULL_LOCK_FROM_ORDER = 5
--- 19.12.2026 (Wunsch des Nutzers: "ab Shadow oder höher muss man 100 % der Animation abwarten"): Shadow, Neon und Galaxy
--- (Config/Variants order >= 4) sperren bei JEDER Seltenheit die ganze Show, auch Gewöhnlich.
local FULL_LOCK_FROM_VARIANT = 4
local function variantOrderOf(card: any): number
	if type(card.variant) ~= "string" or card.variant == "None" then
		return 0
	end
	local def = variantsConfig.get(card.variant)
	return if def ~= nil then tonumber(def.order) or 0 else 0
end
local function fullyLocked(card: any): boolean
	return type(card) == "table"
		and (orderOf(card) >= FULL_LOCK_FROM_ORDER or variantOrderOf(card) >= FULL_LOCK_FROM_VARIANT)
end
local function protectedPending(): boolean
	for _, slot in current.slots do
		if (slot.ctx == nil or not slot.ctx.finalized) and isProtected(slot.view.card) then
			return true
		end
	end
	return false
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
		ClipToDeviceSafeArea = false,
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
		Size = UDim2.new(0, 150, 0, 52),
		BackgroundColor3 = C.locked,
		AutoButtonColor = false,
		TextSize = 20,
		ZIndex = 10,
		Parent = bar,
	}, function()
		call("setFastMode", not call("isFastMode"))
		Reveal.refreshBar()
	end)
	-- 22.12.2026 (Wunsch des Nutzers): Auto Open direkt in der Show an- und ausschalten
	ui.autoButton = Gui.button({
		Name = "Auto",
		LayoutOrder = 2,
		Size = UDim2.new(0, 150, 0, 52),
		BackgroundColor3 = C.locked,
		AutoButtonColor = false,
		Text = "Auto OFF",
		TextSize = 20,
		Visible = false,
		ZIndex = 10,
		Parent = bar,
	}, function()
		local on = call("isAutoOpen") == true
		local job = current.job
		if on then
			call("setAutoOpen", false, nil)
		elseif job ~= nil and job.egg ~= nil then
			call("setAutoOpen", true, job.egg)
		end
		Reveal.refreshBar()
	end)
	ui.skipButton = Gui.button({
		Name = "Skip",
		LayoutOrder = 3,
		Size = UDim2.new(0, 210, 0, 52),
		BackgroundColor3 = C.secondary,
		AutoButtonColor = false,
		Text = "Skip",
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
		Text = "Open again",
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
	for _, button in { ui.skipButton,ui.continueButton,ui.againButton,ui.fastButton,ui.autoButton } do
		candy(button)
	end
	ui.uiScale = Gui.new("UIScale", { Parent = bar })
	local function rescale()
		local abs = screen.AbsoluteSize
		local compact = abs.X < 780
		ui.info.Visible = ui.info.Text ~= "" and not compact
		-- 22.12.2026: Breite der sichtbaren Knöpfe (mit "Auto" sind es bis zu vier), damit sie auch am Handy passen
		local width = 24
		for _, button in { ui.fastButton, ui.autoButton, ui.skipButton, ui.continueButton, ui.againButton } do
			if button.Visible then
				width += button.Size.X.Offset + 12
			end
		end
		width = if compact then math.max(612, width) else math.max(960, width + 260)
		ui.uiScale.Scale = math.clamp(math.min(abs.X / width, abs.Y / 510), .4, 1.3)
	end
	ui.rescale = rescale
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
	ui.fastButton.Text = Gui.emoji("boost", "⚡") .. (if fastOn then " Fast ON" else " Fast OFF")
	ui.fastButton.BackgroundColor3 = if fastOn then C.good else C.locked
	local autoOn = call("isAutoOpen") == true
	ui.autoButton.Visible = call("hasAutoOpen") == true
		and (autoOn or (job ~= nil and job.egg ~= nil and (job.source == "Pack" or job.source == "Auto")))
	ui.autoButton.Text = if autoOn then "Auto ON" else "Auto OFF"
	ui.autoButton.BackgroundColor3 = if autoOn then C.good else C.locked
	if autoOn then
		againWanted = nil
	end
	ui.skipButton.Visible = phase == "show"
	ui.continueButton.Visible = phase == "done"
	-- Eier statt Packs 09.12.2026: nur nach einem eigenen Ei-Kauf (nicht Auto Open, nicht Geschenk)
	ui.againButton.Visible = phase == "done" and job ~= nil and job.source == "Pack" and job.egg ~= nil and not autoOn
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
			table.insert(parts, Gui.emoji("inventory", "🎒") .. " Almost full!")
			nearFull = true
		end
		info = table.concat(parts, "   ")
	end
	ui.info.Text = info
	ui.info.Visible = info ~= "" and ui.screen.AbsoluteSize.X >= 780
	ui.info.TextColor3 = if nearFull then C.warning else C.text
	ui.rescale()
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
	button.Text = if againWanted ~= nil and againWanted == job then "Opening …" else (state.againLabel or "Open again") .. suffix
	-- 16.12.2026: grau, solange der Knopf noch nicht scharf ist (gerade weitergeklickt)
	local armed = os.clock() >= againArmedAt
	button.BackgroundColor3 = if state.enabled and armed then Color3.fromHex("58DF3F") else C.locked
	ui.againFill.Size = UDim2.fromScale(math.clamp(1 - (state.progress or 1), 0, 1), 1)
	if againWanted ~= nil and againWanted ~= job then
		againWanted = nil
	elseif againWanted ~= nil and state.enabled and current.phase == "done" then
		againWanted = nil
		call("requestDraw", job.egg, #job.cards)
	end
end

local function selectDefaultButton()
	if not usingGamepad() then
		return
	end
	-- 16.12.2026: "Weiter" zuerst (A zum Weiterdrücken darf nie das nächste Ei kaufen)
	if ui.continueButton.Visible then
		GuiService.SelectedObject = ui.continueButton
	elseif ui.againButton.Visible then
		GuiService.SelectedObject = ui.againButton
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

--- Modell in ReplicatedStorage/EggModels: Drachen-Eier (eggShell "Drache_...") haben ihr eigenes, sonst das Ei selbst.
local function modelIdOf(job: any): string
	local shell = job.result and job.result.eggShell
	return if type(shell) == "string" and shell:sub(1, 7) == "Drache_" then shell else job.egg
end

local function makeSlot(card: any, portal: string?, eggId: string?): Slot
	local eggColor, eggAccent = eggColorsOf(eggId)
	local view = CardView.new(card, { portal = portal, fullDetail = current.job ~= nil and #current.job.cards == 1, dinoOnly = true, eggColor = eggColor, eggAccent = eggAccent })
	-- echtes Ei-Modell statt Ei-Bild (fehlt es, bleibt das Bild)
	-- 16.12.2026 (Wunsch des Nutzers): Pass-Hybrid-Ei zeigt seine eigene Schale (result.eggShell = "Hybrid")
	local shell = if current.job and type(current.job.result.eggShell) == "string" then current.job.result.eggShell else nil
	-- 18.12.2026: shell mitgeben (Secret-Eier: feste Prozente je Dino)
	local okOdds, errOdds = pcall(EggShow.attachOdds, view, eggId, shell)
	if not okOdds then
		warn(`[DrawUI] Chance {tostring(eggId)}: {errOdds}`)
	end
	local okEgg, errEgg = pcall(EggShow.attachEgg, view, eggId, current.job and current.job.useFallback, shell)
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
	RarityShow.title(ctx)
	HatchLight.aura(ctx)
	pcall(EggShow.backplate, ctx) -- heller Schein hinter dem Dino (Kontrast), auch nach Überspringen
	pcall(EggShow.rarityGlow, ctx) -- 15.12.2026: Leuchten in der Farbe der Seltenheit
	if ctx.view.dinoOnly then
		EggShow.variantFinish(ctx)
	else
		VariantFx.apply(ctx)
	end
	call("onCardRevealed", ctx.card)
end

--- 15.12.2026: Nach dem Überspringen des Eis: Endzustand ohne Variante, dann die Verwandlung (nicht überspringbar,
--- ausser das Spiel schliesst die Bühne: Reveal.skip(true)).
local function morphAfterSkip(ctx: any)
	ctx.morphing = true
	if ui.skipButton then
		ui.skipButton.Visible = false
	end
	ctx.maid:clean()
	Fx.timeScale = 1
	ctx.view:finish()
	ctx.holder.Visible = true
	ctx.holderScale.Scale = 1
	pcall(EggShow.backplate, ctx)
	pcall(EggShow.prepareMorph, ctx)
	ctx.rarityMorph = not ctx.view.variantHidden -- ohne Variante: Drehen mit Seltenheits-Farbe und -Name
	ctx.skipped = false
	local done = false
	local thread = task.spawn(function()
		local ok, err = pcall(EggShow.morph, ctx)
		if not ok then
			warn(`[DrawUI] Varianten-Verwandlung: {err}`)
		end
		done = true
	end)
	local deadline = os.clock() + 4 * ctx.speed + 1
	while not done and not ctx.skipped and os.clock() < deadline do
		task.wait()
	end
	if not done then
		ctx.skipped = true
		pcall(task.cancel, thread)
	end
	ctx.morphing = false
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
	-- Allow the real-time Secret film to finish before the regular result and variant pass.
	local film = kind == "full" and ctx.card.rarity == "Secret"
	local godly = kind == "full" and (ctx.card.dinoId == "Aureon" or ctx.card.dinoId == "Malgrath")
	local deadline = os.clock() + (if godly then 21 elseif film then 16 else Settings.maxShowSeconds or 10)
		+ (if kind == "full" and ctx.spotlight and ctx.card.variant and ctx.card.variant ~= "None" then 3.5 * ctx.speed else 0) -- 15.12.2026: Varianten-Verwandlung
	local locked = false
	while not done and not ctx.skipped and not current.skipAll and os.clock() < deadline do
		-- 15.12.2026: während des Drehens (ab Episch mit Variante) kein Überspringen-Knopf
		local lock = (ctx.morphing == true and isProtected(ctx.card)) or (kind == "full" and fullyLocked(ctx.card))
		if lock ~= locked and ui.skipButton then
			locked = lock
			ui.skipButton.Visible = not lock
		end
		task.wait()
	end
	if not done then
		ctx.skipped = true
		pcall(task.cancel, thread)
	end
	-- 15.12.2026: Ei übersprungen, aber Dino ab Episch mit Variante: Dino ohne Variante zeigen, dann das Drehen
	if kind == "full" and ctx.userSkipped and ctx.spotlight and isProtected(ctx.card) and not current.forceStop then
		morphAfterSkip(ctx)
	end
	finalize(ctx)
	current.activeCtx = nil
	Reveal.refreshBar()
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

--- 22.12.2026: Auto-Ei fertig gezeigt (oder verworfen): der Server darf das nächste kaufen. Wartet noch ein anderes
--- Auto-Ei, meldet erst dieses, sonst wären immer zwei unterwegs.
local function autoShown(job: Job)
	if job.source ~= "Auto" or (job :: any).acked then
		return
	end
	(job :: any).acked = true
	for _, waiting in queue do
		if waiting.source == "Auto" then
			return
		end
	end
	call("autoShown")
end

--- Warteschlange leeren (die Dinos sind gespeichert); verworfene Auto-Eier gelten als gezeigt.
local function dropQueue()
	local auto: Job? = nil
	for _, waiting in queue do
		if waiting.source == "Auto" then
			auto = waiting
		end
	end
	table.clear(queue)
	if auto ~= nil then
		autoShown(auto)
	end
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
	ui.bg.BackgroundTransparency = 1
	Fx.timeScale = 1
	current.job = nil
	current.phase = "idle"
end

local function playSingle(job: Job)
	local slot = makeSlot(job.cards[1], job.portal, job.egg)
	table.insert(current.slots, slot)
	slot.holder.Parent = ui.spot
	if job.cards[1].rarity == "Secret" or job.cards[1].rarity == "Godly" then
		-- The opening shot introduces the egg. Avoid flashing a second egg in the UI.
		slot.holderScale.Scale = 1
	else
		popIn(slot, .22)
		task.wait(.10)
	end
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
		pcall(VariantBackdrop.clear, slot.ctx) -- 19.12.2026: Vollbild weg, kleine Fassung im Raster
		pcall(VariantBackdrop.cell, slot.ctx)
		HatchLight.aura(slot.ctx)
		pcall(EggShow.rarityGlow, slot.ctx)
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
		-- 15.12.2026: übersprungen, aber noch ein grosser Dino offen: kleine Karten sofort (Durchgang unten)
		if current.skipMinor and not isProtected(slot.view.card) then
			continue
		end
		local card = slot.view.card
		local big = orderOf(card) >= Settings.spotlightFromOrder or forcedVariant(card) -- 15.12.2026: Shadow+ immer gross
		if big then
			moveToSpot(slot)
			local ctx = makeCtx(slot, job, true, if index ~= last then Settings.multiShortSpeed or 0.45 else nil)
			if current.skipMinor and not fullyLocked(card) then
				-- 15.12.2026: schon übersprungen: Ei weglassen, nur das Drehen (ab Legendär nie: ganze Show)
				ctx.skipped = true
				ctx.userSkipped = true
			end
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
	current.skipMinor = false
	current.forceStop = false
	current.holdSkip = false
	current.advance = false
	closeRequested = false
	setVisible(true)
	Reveal.refreshBar()
	selectDefaultButton()

	-- Replays use the same camera and input lock, without drawing a card or issuing a reward.
	if job.source == "GodlyPreview" then
		local preview: any = {root=ui.root, card=job.cards[1], preview=true, maid=Gui.maid(),
			stopMusic=function() end}
		current.activeCtx = preview
		local ok, err = pcall(function()
			require(script.Parent.GodlyHatch).play(preview)
		end)
		preview.maid:clean()
		current.activeCtx = nil
		if not ok then warn("[GodlyPreview] " .. tostring(err)) end
		dismiss()
		return
	end

	-- One choice for the whole batch, even if the meshes finish loading mid-show.
	if job.egg then
		local state = EggModel.preload(modelIdOf(job))
		-- 19.12.2026 (Wunsch des Nutzers: "Saison-Pass-Eier sollen beim Öffnen die echten Ei-Modelle sein"): Geschenkte Eier
		-- öffnet man nicht neben dem Ei, ihr Modell ist darum oft noch nicht geladen. Dort länger warten, sonst kam das Block-Ei.
		local deadline = os.clock() + (if job.source == "PackReward" or modelIdOf(job) ~= job.egg then 3 else .18)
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
	againWanted = nil
	againArmedAt = math.max(againArmedAt, os.clock() + Settings.againArmSeconds) -- 16.12.2026: erst nach einer kurzen Pause scharf
	Reveal.refreshBar()
	updateAgainButton() -- 19.12.2026: sofort richtiger Text (sonst kurz die alte Restzeit)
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
	autoShown(job)
	dismiss()
end

--- 22.12.2026: Auto Open läuft: kurz auf das nächste Ei warten, damit die Bühne nicht jedes Mal zu- und wieder aufgeht.
local function waitForAuto(): boolean
	if not visible then
		return false
	end
	Reveal.refreshBar()
	local untilTime = os.clock() + Settings.autoGapSeconds
	while #queue == 0 and os.clock() < untilTime do
		if paused or closeRequested or call("isAutoOpen") ~= true then
			break
		end
		task.wait()
	end
	return #queue > 0
end

local function runLoop()
	while #queue > 0 or waitForAuto() do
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
			autoShown(job)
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
		-- 19.12.2026: seltene Variante (ab Rainbow) bekommt auch bei Auto Open die grosse Show
		if forcedVariant(card) then
			maxOrder = math.max(maxOrder, 4)
		end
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
			local dropped = table.remove(queue, lowest)
			if dropped and source ~= "Auto" then
				autoShown(dropped)
			end
		else
			return false
		end
	end
	if job.egg then EggModel.preload(modelIdOf(job)) end
	table.insert(queue, job)
	ensureRunner()
	return true
end

--- Tippen auf die Bühne: Show überspringen, im Raster die Mitte-Pause überspringen.
-- This only enqueues a local presentation. Ownership is decided by the existing server grants.
function Reveal.godly(id: string, preview: boolean): boolean
	if id ~= "Aureon" and id ~= "Malgrath" then return false end
	if not ui.screen or (preview and (visible or paused or #queue > 0)) then return false end
	return Reveal.push({
		source = if preview then "GodlyPreview" else "GodlyGift",
		cards = {{dinoId=id, name=id, rarity="Godly", rarityName="Godly", rarityOrder=8, variant="None"}},
	})
end

function Reveal.tap()
	noteAdvanceInput()
	if current.phase == "show" then
		Reveal.skip()
	elseif current.phase == "done" then
		current.advance = true
	end
end

--- Laufende Show überspringen (bei mehreren Karten: alle restlichen aufdecken).
function Reveal.skip(force: boolean?)
	noteAdvanceInput() -- 16.12.2026: auch der Knopf "Überspringen"
	if current.phase ~= "show" then
		return
	end
	local ctx = current.activeCtx
	if ctx and ctx.preview then
		ctx.skipped = true
		return
	end
	-- 15.12.2026: Ei überspringbar, das Drehen (ab Episch mit Variante) nicht. force = Pause/Schliessen vom Spiel.
	if force then
		current.forceStop = true
	else
		if ctx and ctx.morphing and isProtected(ctx.card) then
			return
		end
		-- ab Legendär läuft die Show ganz; kleine Karten danach werden trotzdem übersprungen
		if ctx and not ctx.finalized and ctx.spotlight and fullyLocked(ctx.card) then
			current.skipMinor = true
			return
		end
		-- 15.12.2026 (Lücke): auch BEVOR die Show eines Legendären beginnt (Karte springt auf, kleinere Karte läuft
		-- gerade) darf Überspringen ihn nicht mit aufdecken: nur die kleineren Karten kürzen
		-- ganz am Anfang (Ei-Modell lädt noch, es gibt noch keine Karten auf der Bühne): Karten des Auftrags prüfen
		if #current.slots == 0 and current.job and type(current.job.cards) == "table" then
			for _, card in current.job.cards do
				if fullyLocked(card) then
					current.skipMinor = true
					return
				end
			end
		end
		for _, slot in current.slots do
			if (slot.ctx == nil or not slot.ctx.finalized) and fullyLocked(slot.view.card) then
				if ctx and not ctx.finalized and not fullyLocked(ctx.card) then
					ctx.skipped = true
					ctx.userSkipped = true
				end
				current.skipMinor = true
				return
			end
		end
		if protectedPending() then
			if ctx then
				ctx.skipped = true
				ctx.userSkipped = true
			end
			current.skipMinor = true
			current.holdSkip = true
			return
		end
	end
	if ctx then
		ctx.skipped = true
	end
	-- Auch vor dem Start der Show (Aufspringen der Karte) und bei mehreren Karten: alles aufdecken
	current.skipAll = true
	current.holdSkip = true
end

--- "Weiter": fertiges Ergebnis schliessen.
function Reveal.continue()
	noteAdvanceInput()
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
	-- 16.12.2026 (Wunsch des Nutzers): Klicks direkt nach dem Weiterklicken zählen nicht, damit Überspringen nicht
	-- gleich das nächste Ei kauft. 22.12.2026: nur noch kurz (againArmSeconds), danach zählt jeder Klick.
	if os.clock() < againArmedAt then
		return
	end
	local state = call("getDrawButtonState", job.egg)
	if type(state) == "table" and not state.enabled and type(state.remaining) == "number" then
		againWanted = job -- Kauf-Abstand läuft noch: gleich danach öffnen
		return
	end
	call("requestDraw", job.egg, #job.cards)
end

--- Hauptaktion (Leertaste, Enter, Controller A): überspringen bzw. schliessen.
--- 16.12.2026 (Wunsch des Nutzers): kauft NIE (früher "Nochmal öffnen", sobald die Show fertig war: wer schnell
--- weiterdrückte, öffnete so das nächste Ei).
function Reveal.primaryAction()
	noteAdvanceInput()
	if current.phase == "show" then
		Reveal.skip()
	elseif current.phase == "done" then
		current.advance = true
	end
end

--- Zweitaktion (Controller B, Rücktaste): überspringen bzw. schliessen.
function Reveal.secondaryAction()
	Reveal.continue()
end

function Reveal.isVisible(): boolean
	return visible
end

--- true, solange eine Show läuft oder noch wartet (auch pausiert im Kampf). Für Meldungen, die nicht spoilern sollen.
function Reveal.isBusy(): boolean
	return visible or #queue > 0 or (runner ~= nil and coroutine.status(runner) ~= "dead")
end

--- Pausiert die Bühne (z. B. im Kampf): laufende Show wird übersprungen und geschlossen, wartende
--- Ergebnisse kommen nach der Pause.
function Reveal.setPaused(on: boolean)
	paused = on
	if on then
		Reveal.skip(true)
		current.advance = true
	end
end

--- Wartende Shows verwerfen (die Karten sind trotzdem gespeichert).
function Reveal.clearQueue()
	dropQueue()
end

--- Alles schliessen (z. B. bevor das Inventar aufgeht): wartende Shows verwerfen, laufende Show
--- überspringen, Bühne ausblenden. Die Karten sind trotzdem gespeichert.
function Reveal.closeAll()
	dropQueue()
	if current.phase == "idle" then
		closeRequested = visible -- leere Bühne zwischen zwei Auto-Eiern (waitForAuto): sofort zu
		return
	end
	closeRequested = true
	Reveal.skip(true)
end

return Reveal
