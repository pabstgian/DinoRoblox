--!nonstrict
--[[
	Egg previews use the selected stand's actual shell and the same target as the hatch buttons.
	EggWorld projects the moving shell after each camera update. A new target invalidates both
	old layers immediately. The normal ProximityPrompt still owns input and range.
	The roster uses lifetime discoveries. Species and base odds still come from Eggs and Packs.
]]

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DinoBuilder = require(Shared:WaitForChild("Modules"):WaitForChild("DinoBuilder") :: ModuleScript)
local EggModel = require(Shared:WaitForChild("Modules"):WaitForChild("EggModel") :: ModuleScript)
local ConfigFolder = Shared:WaitForChild("Config")
local Eggs = require(ConfigFolder:WaitForChild("Eggs") :: ModuleScript)
local Dinos = require(ConfigFolder:WaitForChild("Dinos") :: ModuleScript)
local Data = require(Shared:WaitForChild("Data") :: ModuleScript)
local Packs = require(ConfigFolder:WaitForChild("Packs") :: ModuleScript)
local Dragons = require(ConfigFolder:WaitForChild("Dragons") :: ModuleScript) :: any

local Client = script.Parent.Parent
local UIStyle = Client:WaitForChild("UIStyle")
local Aura = require(UIStyle:WaitForChild("Aura") :: ModuleScript)
local EggDiscoveries = require(UIStyle:WaitForChild("EggDiscoveries") :: ModuleScript)
local EggWorld = require(UIStyle:WaitForChild("EggWorld") :: ModuleScript)
local Theme = require(UIStyle:WaitForChild("Theme") :: ModuleScript)
local Kit = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local WorldLock = require(Client:WaitForChild("UI"):WaitForChild("WorldLock") :: ModuleScript)

local localPlayer = Players.LocalPlayer
local playerGui = localPlayer:WaitForChild("PlayerGui")

local EggPreviewController = {}

---------------------------------------------------------------------------
-- Einstellungen (leicht änderbar). Masse in virtuellen Pixeln (Theme.computeScale).
---------------------------------------------------------------------------
local SETTINGS = {
	--- Prompt der Ei-Tribüne (Config/MapLook/Lobby `eggs.action` / `eggs.promptName`).
	promptAction = "EggBuy",
	promptName = "EggBuyPrompt",
	--- 10.12.2026: zweiter Prompt für 3 Eier (nur mit Triple Open), MenuController SETTINGS.eggTripleAction.
	tripleAction = "EggTriple",
	tripleName = "EggTriplePrompt",
	tripleText = "Open 3 eggs",
	tripleKey = Enum.KeyCode.T,
	tripleGamepadKey = Enum.KeyCode.ButtonY,
	--- Menü-Band 10–19, unter offenen Tafeln (Theme.displayOrder.menus = 16) und über dem HUD (10).
	displayOrder = Theme.displayOrder.hud + 1,
	-- Four portraits per row. EggWorld scales the complete panel in a single pass.
	columns = 4,
	tile = Vector2.new(79, 74),
	tileCompact = Vector2.new(53, 50),
	chancePlaceholder = "?%",
	checkEvery = 0.3,
}

---------------------------------------------------------------------------
-- ZIEH-CHANCE: einzige Stelle für die Prozente der Vorschau
---------------------------------------------------------------------------

--- Zieh-Chance eines Dinos in einem Ei als Anteil (0..1) oder nil (= Platzhalter "?%").
--- Grundchance (Glück 1, ohne Traits): Packs.eggOdds -> Chance der Seltenheit, geteilt durch die Arten dieser
--- Seltenheit im Pool des Eis. Je Ei einmal gerechnet. Alle Anzeigen der Vorschau gehen nur über diese Funktion.
local chanceCache: { [string]: { [string]: number } } = {}
function EggPreviewController.chanceOf(eggId: string, dinoId: string): number?
	local cached = chanceCache[eggId]
	if cached == nil then
		local egg = Eggs.get(eggId)
		if egg == nil then
			return nil
		end
		local ok, result = pcall(function()
			local pool = Packs.defaultPool(egg)
			local odds = Packs.eggOdds(1, egg, pool, nil)
			local perDino: { [string]: number } = {}
			for rarityId, list in pool do
				local count = #list
				local p = odds[rarityId] or 0
				if count > 0 then
					for _, id in list do
						perDino[id] = p / count
					end
				end
			end
			return perDino
		end)
		if not ok then
			warn(`[EggPreview] Chancen für {eggId} nicht berechnet: {result}`)
			return nil
		end
		cached = result
		chanceCache[eggId] = result
	end
	return cached[Dragons.sourceOf(dinoId)] -- 20.12.2026: Drache = gleiche Chance wie seine Dino-Art
end

-- Keep the displayed percentage close to the base roll, including sub-1% outcomes.
local function chanceText(p: number?): string
	if type(p) ~= "number" or p ~= p or p < 0 then return SETTINGS.chancePlaceholder end
	if p == 0 then return "0%" end
	local percent = p * 100
	if percent < 0.000001 then return "<0,000001%" end
	local digits = math.clamp(1 - math.floor(math.log10(percent)), 2, 6)
	local value = string.format("%." .. digits .. "f", percent)
	value = value:gsub("0+$", ""):gsub("%.$", ""):gsub("%.", ",")
	return value .. "%"
end

---------------------------------------------------------------------------
-- Daten
---------------------------------------------------------------------------
type Species = { dinoId: string, name: string, rarity: string }

local function dinoName(dinoId: string): string
	local def = Dinos.byId and Dinos.byId[dinoId]
	return if def and type(def.displayName) == "string" then def.displayName else dinoId
end

local function rarityOf(dinoId: string): string
	local ok, rarity = pcall(Data.getRarity, dinoId)
	if ok and type(rarity) == "string" and Theme.rarities[rarity] then
		return rarity
	end
	local planned = Eggs.rarityPlan and Eggs.rarityPlan[dinoId]
	return if type(planned) == "string" then planned else "Common"
end

--- Alle Arten eines Eis, sortiert von Gewöhnlich bis Secret (gleich: Name). Secret nur im Spezial-Ei.
function EggPreviewController.speciesOf(eggId: string): { Species }
	local info = Eggs.get(eggId)
	local list: { Species } = {}
	if info == nil then
		return list
	end
	local secretAllowed = info.kind == "Special" or info.allowSecret == true
	local inDragonWorld = Dragons.isActive(localPlayer)
	for _, sourceId in info.pool do
		local dinoId = if inDragonWorld then Dragons.idFor(sourceId) or sourceId else sourceId
		local rarity = rarityOf(dinoId)
		if rarity ~= "Secret" or secretAllowed then
			table.insert(list, { dinoId = dinoId, name = dinoName(dinoId), rarity = rarity })
		end
	end
	table.sort(list, function(a, b)
		local oa, ob = Theme.rarity(a.rarity).order, Theme.rarity(b.rarity).order
		if oa ~= ob then
			return oa < ob
		end
		return a.name < b.name
	end)
	return list
end

---------------------------------------------------------------------------
-- Andere Controller (verzögert, pcall; fehlen sie, gilt "nicht offen")
---------------------------------------------------------------------------
local function controller(name: string): any
	local module = script.Parent:FindFirstChild(name)
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, result = pcall(require, module)
	return if ok and type(result) == "table" then result else nil
end

local function isOpen(name: string): boolean
	local c = controller(name)
	if c == nil or type(c.isOpen) ~= "function" then
		return false
	end
	local ok, result = pcall(c.isOpen)
	return ok and result == true
end

--- true, wenn die Vorschau gerade nicht stören darf (Menü, Zieh-Fenster, Kampf).
local function blocked(): boolean
	if playerGui:GetAttribute("DinosaurrOverlayQuiet") == true or localPlayer:GetAttribute("InBattle") == true then
		return true
	end
	return isOpen("MenuController") or isOpen("DrawUIController") or isOpen("BattleUIController")
end

---------------------------------------------------------------------------
-- Tafel (wird beim ersten Ei gebaut)
---------------------------------------------------------------------------
type Portrait = {
	button: TextButton,
	fill: UIGradient,
	rim: UIStroke,
	gloss: Frame,
	shadow: Frame,
	art: ViewportFrame,
	model: Model?,
	odds: TextLabel,
}

type Ui = {
	gui: ScreenGui,
	root: Frame,
	scale: UIScale,
	holder: Frame,
	open: UIScale,
	grid: Frame,
	access: Frame,
	lock: Frame,
	lockText: TextLabel,
	cards: { Portrait },
	species: { Species },
	autoButton: any?,
	autoSize: Vector2?,
	autoIcon: string?,
	autoKey: string?,
}

local ui: Ui? = nil
local currentEgg: string? = nil
local meteorMode = false
local shown = false
local activePrompt: ProximityPrompt? = nil
local target: (ProximityPrompt | Model)? = nil
local viewport = Vector2.new(1280, 720)
local deviceScale = 1
local METEOR_RADIUS = 28 -- same horizontal preview range as before

local function setShown(visible: boolean)
	shown = visible
	if not visible then EggWorld.clear() end
end

local function anchor(u: Ui)
	if target and shown and currentEgg then
		EggWorld.follow(target, currentEgg, u.gui, u.root, u.scale, u.holder, deviceScale, METEOR_RADIUS, u.access)
	end
end

local autoRowOn = false
--- Zeichnet den Auto-Open-Knopf (wird im Abschnitt Auto-Open-Knopf gesetzt).
local refreshAuto: () -> () = function() end

local function compact(): boolean
	return Theme.isCompact(viewport)
end

local function openShop(eggId: string, dinoId: string)
	local menu = controller("MenuController")
	if menu and type(menu.open) == "function" then
		pcall(menu.open, "Shop", { tab = "packs", egg = eggId, dinoId = dinoId })
	end
end

-- Discovery affects the silhouette and backdrop only, never the species order or odds.
local black = Color3.new(0, 0, 0)
local white = Theme.colors.white
local hiddenFill = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(79, 79, 79)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(115, 115, 115)),
	ColorSequenceKeypoint.new(0.8, Color3.fromRGB(42, 42, 42)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(8, 8, 8)),
})
local finishes: { [string]: ColorSequence } = {}
local function rarityFill(id: string): ColorSequence
	if finishes[id] then return finishes[id] end
	-- Match the index card palette without spawning any animated rarity effects.
	local base = Theme.rarityColor(id)
	local shade = Theme.cardColors(id)
	if id == "Common" then base = base:Lerp(Theme.families.collect.top, 0.25) end
	local top, bottom = base:Lerp(white, 0.22), shade.bottom:Lerp(base, 0.32)
	if id == "Secret" then
		top, base, bottom = shade.top:Lerp(Theme.variants.Galaxy.color, 0.35), shade.top, shade.bottom
	end
	local fill = ColorSequence.new({
		ColorSequenceKeypoint.new(0, top),
		ColorSequenceKeypoint.new(0.42, base),
		ColorSequenceKeypoint.new(1, bottom),
	})
	finishes[id] = fill
	return fill
end

local function portrait(parent: Frame, index: number): Portrait
	local button = Kit.new("TextButton", {
		Name = "Card", LayoutOrder = index, textStroke = false,
	}, parent)
	local face = Kit.new("Frame", {
		Name = "Face", AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = white, corner = 9,
	}, button)
	local fill = Kit.new("UIGradient", { Rotation = 90, Color = hiddenFill }, face)
	local rim = Kit.new("UIStroke", {
		Name = "Rim", Color = black, Thickness = 1.8, BorderStrokePosition = Enum.BorderStrokePosition.Inner,
	}, face)
	local gloss = Kit.new("Frame", {
		Name = "Gloss", Size = UDim2.fromScale(1, 1), BackgroundColor3 = white,
		Visible = false, corner = 9,
		gradient = { rotation = 25, transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.50, 1),
			NumberSequenceKeypoint.new(0.505, 0.89), NumberSequenceKeypoint.new(0.635, 0.89),
			NumberSequenceKeypoint.new(0.64, 1), NumberSequenceKeypoint.new(0.685, 1),
			NumberSequenceKeypoint.new(0.69, 0.92), NumberSequenceKeypoint.new(0.74, 0.92),
			NumberSequenceKeypoint.new(0.745, 1), NumberSequenceKeypoint.new(1, 1),
		}) },
	}, face)
	local shadow = Aura.glow(face, Theme.colors.outline, 0.36, 2)
	shadow.Position = UDim2.fromScale(0.5, 0.63)
	shadow.Size = UDim2.fromScale(0.6, 0.09)
	local art = Kit.new("ViewportFrame", {
		Name = "Dino", AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.356), Size = UDim2.fromScale(0.95, 0.63),
		Ambient = Color3.fromRGB(200, 200, 200), LightColor = white,
		LightDirection = Vector3.new(-0.4, -1, -0.6), ImageColor3 = black, ZIndex = 3,
	}, face)
	art.CurrentCamera = Kit.new("Camera", { FieldOfView = 30 }, art)
	local odds = Kit.text({
		Name = "Odds", font = "number", color = white, TextScaled = true, TextWrapped = false,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.836),
		Size = UDim2.fromScale(0.92, 0.26), textStroke = false, ZIndex = 4,
	}, face)
	Kit.new("UIStroke", { Color = black, Thickness = 1.9 }, odds)
	Kit.fx.interactive(button, face, nil)
	button.Activated:Connect(function()
		if shown and ui and ui.gui.Enabled and currentEgg and button.Visible then
			local species = ui.species[index]
			if species then
				openShop(currentEgg, species.dinoId)
			end
		end
	end)
	return { button = button, fill = fill, rim = rim, gloss = gloss, shadow = shadow, art = art, odds = odds }
end

local function refreshDiscoveries(u: Ui)
	for i, species in u.species do
		local card = u.cards[i]
		local found = EggDiscoveries.isFound(species.dinoId)
		card.art.ImageColor3 = if found then white else black
		card.fill.Color = if found then rarityFill(species.rarity) else hiddenFill
		card.rim.Color = if found then white else black
		card.rim.Transparency = if found then 0.43 else 0
		card.gloss.Visible = found
		card.shadow.Visible = found
	end
end

-- Fit all eight corners of each visible part in one pass. Each corner contributes
-- one bound per side of the camera frustum, including its depth. This centers the
-- actual silhouette of long tails and horns even when the model pivot is off-axis.
local angle = CFrame.lookAt(Vector3.zero, Vector3.new(0.75, -0.35, 1))
local function frameDino(art: ViewportFrame, model: Model)
	local camera = art.CurrentCamera
	local slopeY = math.tan(math.rad(camera.FieldOfView / 2)) / 1.05
	local slopeX = slopeY * (SETTINGS.tile.X * art.Size.X.Scale) / (SETTINGS.tile.Y * art.Size.Y.Scale)
	local left, right, low, high = math.huge, -math.huge, math.huge, -math.huge
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.99 then
			local relative = angle:ToObjectSpace(part.CFrame)
			local half = part.Size * 0.5
			for x = -1, 1, 2 do
				for y = -1, 1, 2 do
					for z = -1, 1, 2 do
						local v = relative * Vector3.new(half.X * x, half.Y * y, half.Z * z)
						left = math.min(left, v.X - v.Z * slopeX)
						right = math.max(right, v.X + v.Z * slopeX)
						low = math.min(low, v.Y - v.Z * slopeY)
						high = math.max(high, v.Y + v.Z * slopeY)
					end
				end
			end
		end
	end
	if left == math.huge then return end
	local distance = math.max((right - left) / (2 * slopeX), (high - low) / (2 * slopeY))
	camera.CFrame = angle * CFrame.new((left + right) * 0.5, (low + high) * 0.5, distance)
end

-- Respect the same frame budget as inventory cards. Switching eggs invalidates
-- pending work. Discovery changes only repaint existing views, never rebuild them.
local function loadPortraits(u: Ui, list: { Species })
	local limit = if Kit.isTouch() then Kit.Settings.buildsPerFrameTouch else Kit.Settings.buildsPerFramePc
	local done, started = 0, os.clock()
	for index, species in list do
		if u.species ~= list or ui ~= u or not shown then return end
		local card = u.cards[index]
		if card.model then continue end
		if done >= limit or os.clock() - started > Kit.Settings.buildBudgetSeconds then
			RunService.Heartbeat:Wait()
			if u.species ~= list or ui ~= u or not shown then return end
			done, started = 0, os.clock()
		end
		local ok, model = pcall(DinoBuilder.build, species.dinoId, {
			variant = "None", scale = 1, detail = "low", animated = false, anchored = true, castShadow = false,
		})
		if ok and model then
			model:RemoveTag(DinoBuilder.Settings.tag)
			model:PivotTo(CFrame.new())
			frameDino(card.art, model)
			model.Parent = card.art
			card.model = model
		else
			warn(`[EggPreview] Portrait unavailable for {species.dinoId}: {model}`)
		end
		done += 1
	end
end

local function buildUi(): Ui
	local gui = Kit.new("ScreenGui", {
		Name = "EggPreview", Enabled = false, ResetOnSpawn = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = SETTINGS.displayOrder,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
	}, playerGui)
	local root = Kit.new("Frame", { Name = "Root", Size = UDim2.fromOffset(0, 0) }, gui)
	local scale = Kit.new("UIScale", { Name = "DeviceScale" }, root)
	local holder = Kit.new("Frame", {
		Name = "Preview", AnchorPoint = Vector2.new(0.5, 1), Visible = false, ZIndex = 2,
	}, root)
	local open = Kit.new("UIScale", { Name = "Open" }, holder)
	local shell = Kit.new("Frame", {
		Name = "Shell", Size = UDim2.fromScale(1, 1), corner = 14,
		BackgroundColor3 = white,
		gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.panelBottom },
		stroke = { color = Color3.fromRGB(7, 8, 20), thickness = 2.2 },
	}, holder)
	Kit.new("UIShadow", {
		Name = "Shadow", Color = Color3.fromRGB(4, 6, 13), Transparency = 0.44,
		Offset = UDim2.fromOffset(0, 4), BlurRadius = UDim.new(0, 8),
	}, shell)
	Kit.new("UIStroke", {
		Name = "InnerRim", BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		Color = white, Thickness = 1.2, Transparency = 0.76,
	}, shell)
	local grid = Kit.new("Frame", { Name = "Dinos", Size = UDim2.fromScale(1, 1) }, shell)

	-- EggWorld positions this sibling with the matching hatch controls.
	local access = Kit.new("Frame", {
		Name = "Access", AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 7,
	}, gui)
	Kit.new("UIScale", { Name = "Scale", Scale = 0 }, access)
	local lock = Kit.new("Frame", {
		Name = "Lock", Visible = false, Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = white, corner = 12,
		stroke = { color = Theme.colors.outline, thickness = 2.8 },
		gradient = { top = Theme.colors.panelTop, bottom = Theme.colors.field },
	}, access)
	Kit.new("UIStroke", {
		BorderStrokePosition = Enum.BorderStrokePosition.Inner, Color = white, Thickness = 1.5, Transparency = 0.7,
	}, lock)
	Kit.icon("lock", 23, lock, {
		AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 7, 0.5, 0), ZIndex = 2,
	})
	local lockText = Kit.text({
		Name = "Text", Position = UDim2.fromOffset(33, 5), Size = UDim2.new(1, -41, 1, -10),
		textStroke = 1.4, TextWrapped = true, TextScaled = true, ZIndex = 2,
	}, lock)
	Kit.new("UITextSizeConstraint", { MaxTextSize = 17, MinTextSize = 7 }, lockText)
	return {
		gui = gui, root = root, scale = scale, holder = holder, open = open,
		grid = grid, access = access, lock = lock, lockText = lockText, cards = {}, species = {},
	}
end

local function layoutGrid(u: Ui)
	local small = compact()
	local tile = if small then SETTINGS.tileCompact else SETTINGS.tile
	local gap = if small then 3 else 4
	local padding = if small then 4 else 6
	local count = #u.species
	local columns = math.min(count, SETTINGS.columns)
	local rows = math.ceil(count / SETTINGS.columns)
	local width = columns * (tile.X + gap) - gap + 2 * padding
	local height = rows * (tile.Y + gap) - gap + 2 * padding
	u.holder.Size = UDim2.fromOffset(width, height)
	for i = 1, count do
		local column = (i - 1) % SETTINGS.columns
		local row = math.floor((i - 1) / SETTINGS.columns)
		local rowLength = math.min(SETTINGS.columns, count - row * SETTINGS.columns)
		local left = padding + (columns - rowLength) * (tile.X + gap) * 0.5
		local b = u.cards[i].button
		b.Position = UDim2.fromOffset(left + column * (tile.X + gap), padding + row * (tile.Y + gap))
		b.Size = UDim2.fromOffset(tile.X, tile.Y)
	end
end

local function applyScale(u: Ui)
	local size = u.gui.AbsoluteSize
	if size.X < 1 or size.Y < 1 then return end
	deviceScale = Theme.computeScale(size, Kit.isTouch())
	viewport = size / deviceScale
end

local function layoutAccess(u: Ui, eggId: string)
	local small = compact()
	local locked = not WorldLock.isEggUnlocked(eggId)
	u.lock.Visible = locked
	if locked then
		u.access.Size = UDim2.fromOffset(if small then 142 else 176, 50)
		u.lockText.Text = WorldLock.eggLockText(eggId, false)
	end
	autoRowOn = not locked and not meteorMode
	u.access.Visible = not meteorMode
	if autoRowOn then
		u.access.Size = UDim2.fromOffset(if small then 130 else 142, 50)
	end
	refreshAuto()
end

local function fill(u: Ui, eggId: string)
	local list = EggPreviewController.speciesOf(eggId)
	if #list == 0 then return false end
	u.species = list
	for i, species in list do
		local card = u.cards[i]
		if not card then
			card = portrait(u.grid, i)
			u.cards[i] = card
		end
		if card.model and card.model:GetAttribute("DinoId") ~= species.dinoId then
			card.model:Destroy()
			card.model = nil
		end
		card.button.Visible = true
		card.odds.Text = chanceText(EggPreviewController.chanceOf(eggId, species.dinoId))
	end
	for i = #list + 1, #u.cards do
		local card = u.cards[i]
		card.button.Visible = false
		if card.model then
			card.model:Destroy()
			card.model = nil
		end
	end
	layoutGrid(u)
	layoutAccess(u, eggId)
	refreshDiscoveries(u)
	task.defer(loadPortraits, u, list)
	return true
end

local function getUi(): Ui
	local existing = ui
	if existing and existing.gui.Parent then
		return existing
	end
	local made = buildUi()
	ui = made
	applyScale(made)
	made.gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		applyScale(made)
		if shown and currentEgg then
			layoutGrid(made)
			layoutAccess(made, currentEgg)
			anchor(made)
		end
	end)
	return made
end

local function animateIn(u: Ui)
	local a = Theme.anim
	u.holder.Visible = true
	anchor(u)
	u.open.Scale = a.openFrom
	TweenService:Create(u.open, TweenInfo.new(a.openTime, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

-- Never look up a stand by id alone. Several world copies share the same ids.
function EggPreviewController.show(eggId: string, source: (ProximityPrompt | Model)?)
	local nextTarget = source or activePrompt
	if not nextTarget or not Eggs.get(eggId) then return end
	local same = target == nextTarget and currentEgg == eggId
	if not same then
		setShown(false)
		target = nextTarget
		currentEgg = eggId
		-- Drachen-Arena: das Modell laden, das beim Öffnen erscheint (Config/DragonEggs)
		local DragonEggs = require(ConfigFolder.DragonEggs) :: any
		local dragon = DragonEggs.modelName(game:GetService("Players").LocalPlayer:GetAttribute("InDrachenwelt"), eggId)
		EggModel.preload(if dragon then DragonEggs.shellPrefix .. dragon else eggId)
	end
	local u = getUi()
	if target ~= nextTarget or currentEgg ~= eggId then return end
	if blocked() then
		setShown(false)
		u.holder.Visible = false
		return
	end
	if not shown and fill(u, eggId) and target == nextTarget and currentEgg == eggId then
		setShown(true)
		animateIn(u)
	end
end

function EggPreviewController.hide()
	target, currentEgg = nil, nil
	setShown(false)
	if ui then ui.holder.Visible = false end
end

function EggPreviewController.isShown(): boolean
	return shown and ui ~= nil and ui.gui.Enabled
end

--[[
	Taste T = 3 Eier (10.12.2026, Wunsch des Nutzers): nur mit Triple Open (Gamepass oder Zeit-Boost, Stand vom
	Server über DrawUIController.hasTripleOpen). Dann legt der Client neben den Ei-Prompt des nächsten Eis einen
	eigenen, nur lokal sichtbaren Prompt (Taste T, Handy: antippen) mit LobbyAction "EggTriple"; ausgelöst kauft der
	MenuController 3 Eier. Ohne Pass gibt es den Prompt nicht. Der Server prüft den Pass noch einmal (noTriplePass).
]]
local triplePrompt: ProximityPrompt? = nil
local tripleGoneAt = -math.huge -- wann der T-Prompt zuletzt verschwand (Ei geht auf, Figur läuft weg)
local drawModule: any = nil

local function drawController(): any
	if drawModule == nil then
		local module = script.Parent:FindFirstChild("DrawUIController")
		local ok, result = false, nil
		if module and module:IsA("ModuleScript") then
			ok, result = pcall(require, module)
		end
		drawModule = if ok and type(result) == "table" then result else false
	end
	return if drawModule then drawModule else nil
end

local function hasTripleOpen(): boolean
	local draw = drawController()
	if draw == nil or type(draw.hasTripleOpen) ~= "function" then
		return false
	end
	local ok, result = pcall(draw.hasTripleOpen)
	return ok and result == true
end

---------------------------------------------------------------------------
-- Auto-Open-Knopf (16.12.2026, Wunsch des Nutzers)
---------------------------------------------------------------------------
--[[
	Eigener Knopf neben Öffnen, nur am Ei der Tribüne (nicht am Meteor-Ei, nicht an gesperrten Eiern):
	  "AUTO: AUS" (grau)        antippen startet Auto Open für DIESES Ei (DrawUIController.setAutoOpen(true, eggId))
	  "AUTO: AN"  (grün)       antippen stoppt sofort
	  "🔒 AUTO OPEN" (gold)    kein Gamepass / keine Freischaltung: Kauf-Fenster wie im Shop (DrawUIController.purchase)
	Läuft Auto Open an einem anderen Ei, steht hier AUS; antippen wechselt auf dieses Ei. Der Server prüft alles
	(Pass oder Freischaltung, Geld, Inventar, Abstand zum Ei: Config.Draw.autoOpen.maxEggDistance) und stoppt Auto
	Open auch selbst (zu wenig Geld, weggelaufen, Tod, anderes Zeitalter).
]]
local function autoState(): any
	local draw = drawController()
	if draw == nil or type(draw.getState) ~= "function" then
		return nil
	end
	local ok, s = pcall(draw.getState)
	return if ok and type(s) == "table" then s else nil
end

local function onAutoClick()
	local eggId = currentEgg
	local draw = drawController()
	if eggId == nil or meteorMode or draw == nil or not shown or not autoRowOn then
		return
	end
	if not activePrompt or not activePrompt.Parent or not EggWorld.isActive(activePrompt.Parent) then
		return
	end
	local s = autoState()
	if s == nil or s.loaded ~= true or s.autoPending == true then
		return
	end
	if s.hasAutoOpen ~= true then
		if type(draw.purchase) == "function" then
			pcall(draw.purchase, "AutoOpen")
		end
		return
	end
	local running = s.autoOpen == true and s.autoEgg == eggId
	if type(draw.setAutoOpen) == "function" then
		pcall(draw.setAutoOpen, not running, eggId)
	end
	refreshAuto()
end

local function ensureAutoButton(u: Ui, icon: string): any
	local size = Vector2.new(u.access.Size.X.Offset, u.access.Size.Y.Offset)
	local existing = u.autoButton
	if existing and u.autoSize == size and u.autoIcon == icon and existing.button.Parent ~= nil then
		return existing
	end
	if existing then
		existing.destroy()
	end
	local handle = Kit.button({
		name = "AutoOpenToggle",
		text = "AUTO: OFF",
		icon = icon,
		color = "inactive",
		size = size,
		anchor = Vector2.new(0.5, 0.5),
		position = UDim2.fromScale(0.5, 0.5),
		parent = u.access,
		textSize = if compact() then 14 else 16,
		iconScale = 0.48,
		zIndex = 6,
		studs = false,
		shadow = false,
		onClick = function()
			onAutoClick()
		end,
	})
	u.autoButton = handle
	u.autoSize = size
	u.autoIcon = icon
	u.autoKey = nil
	return handle
end

refreshAuto = function()
	local u = ui
	if u == nil then
		return
	end
	if not autoRowOn or currentEgg == nil then
		if u.autoButton then
			u.autoButton.button.Visible = false
		end
		return
	end
	local s = autoState()
	local icon = if s and s.loaded and not s.hasAutoOpen then "lock" else "rebirth"
	local handle = ensureAutoButton(u, icon)
	handle.button.Visible = true
	-- 22.12.2026 (Wunsch des Nutzers): AUS ist grau, das Blau sah von Anfang an eingeschaltet aus. Nur AN leuchtet (grün).
	local text, color, enabled = "AUTO: OFF", "inactive", true
	if s == nil or s.loaded ~= true then
		text, color, enabled = "AUTO: OFF", "inactive", true -- 21.12.2026: immer AUS, nie ein Warte-Knopf
	elseif s.hasAutoOpen ~= true then
		text, color, enabled = "AUTO OPEN", "amber", true
	elseif s.autoOpen == true and s.autoEgg == currentEgg then
		text, color, enabled = "AUTO: ON", "confirm", true
	end
	local key = `{text}|{color}|{enabled}`
	if u.autoKey ~= key then
		u.autoKey = key
		handle.setText(text)
		handle.setColor(color)
		handle.setEnabled(enabled)
	end
end

local function removeTriple()
	local old = triplePrompt
	triplePrompt = nil
	if old then
		tripleGoneAt = os.clock()
		old:Destroy()
	end
end

--- 22.12.2026 (Meldung des Nutzers: beim Dreifach-Öffnen ging das Team-Fenster auf): T gehört dem Ei, solange der T-Prompt
--- da ist, ein Ei aufgeht und kurz danach. MenuController/Hud öffnet dann kein Fenster mit dieser Taste.
function EggPreviewController.ownsKey(key: Enum.KeyCode): boolean
	if key ~= SETTINGS.tripleKey then
		return false
	end
	if triplePrompt ~= nil or os.clock() - tripleGoneAt < 2 then
		return true
	end
	local draw = drawController()
	if type(draw) ~= "table" or type(draw.isRevealBusy) ~= "function" then
		return false
	end
	local ok, busy = pcall(draw.isRevealBusy)
	return ok and busy == true
end

--- T-Prompt an den Ei-Prompt `prompt` hängen (oder entfernen, wenn kein Triple Open).
local function placeTriple(prompt: ProximityPrompt)
	local triple = hasTripleOpen()
	if activePrompt ~= prompt then return end
	if not triple then
		removeTriple()
		return
	end
	local anchor = prompt.Parent
	if anchor == nil then
		removeTriple()
		return
	end
	if triplePrompt and triplePrompt.Parent == anchor then
		return
	end
	removeTriple()
	local p = Instance.new("ProximityPrompt")
	p.Name = SETTINGS.tripleName
	p.ActionText = SETTINGS.tripleText
	p.ObjectText = prompt.ObjectText
	p.KeyboardKeyCode = SETTINGS.tripleKey
	p.GamepadKeyCode = SETTINGS.tripleGamepadKey
	p.MaxActivationDistance = prompt.MaxActivationDistance
	p.RequiresLineOfSight = prompt.RequiresLineOfSight
	p.HoldDuration = prompt.HoldDuration
	p.Exclusivity = prompt.Exclusivity
	p.Style = prompt.Style
	p:SetAttribute("LobbyAction", SETTINGS.tripleAction)
	p:SetAttribute("PackId", prompt:GetAttribute("PackId"))
	p:SetAttribute("EggId", prompt:GetAttribute("EggId"))
	p.Parent = anchor
	triplePrompt = p
end

local function eggIdOf(prompt: ProximityPrompt): string?
	local id = prompt:GetAttribute("EggId") or prompt:GetAttribute("PackId")
	if type(id) ~= "string" then
		local parent = prompt.Parent
		id = parent and (parent:GetAttribute("EggId") or parent:GetAttribute("PackId"))
	end
	return if type(id) == "string" and Eggs.get(id) ~= nil then id else nil
end

local function isEggPrompt(prompt: ProximityPrompt): boolean
	return prompt:GetAttribute("LobbyAction") == SETTINGS.promptAction or prompt.Name == SETTINGS.promptName
end

local function onShown(prompt: ProximityPrompt)
	if not isEggPrompt(prompt) then
		return
	end
	local eggId = eggIdOf(prompt)
	if eggId == nil then
		return
	end
	activePrompt = prompt
	meteorMode = false
	EggPreviewController.show(eggId, prompt)
	placeTriple(prompt)
end

local function onHidden(prompt: ProximityPrompt)
	if prompt ~= activePrompt then return end
	activePrompt = nil
	removeTriple()
	EggPreviewController.hide()
end

--- Menü/Kampf auf: verstecken; wieder zu und Prompt noch da: zeigen. Läuft nur, solange ein Ei-Prompt aktiv ist.
local function watch()
	while true do
		task.wait(SETTINGS.checkEvery)
		local prompt = activePrompt
		if prompt ~= nil then
			if not prompt:IsDescendantOf(workspace) or not prompt.Enabled then
				activePrompt = nil
				removeTriple()
				EggPreviewController.hide()
			else
				-- Triple Open eben gekauft (oder abgelaufen): T-Prompt nachziehen
				placeTriple(prompt)
			end
			if activePrompt ~= nil and currentEgg ~= nil then
				local u = ui
				refreshAuto() -- 16.12.2026: Auto-Open-Knopf (Wartezeit abgelaufen, Pass gekauft …)
				if blocked() then
					if shown and u then
						setShown(false)
						u.holder.Visible = false
					end
				elseif not shown and u and fill(u, currentEgg) then
					setShown(true)
					animateIn(u)
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- Meteor-Ei (16.12.2026, Wunsch des Nutzers: "die Dinos sieht man noch nicht")
-- Ein Meteor-Ei im Krater (Tag "MeteorLoot", Attribut LootKey "Egg_<Variante>") gibt einen Dino aus dem höchsten offenen
-- MÜNZ-Ei des Spielers (Server: DrawService.getBestCoinEggId). Steht der Spieler in der Nähe, zeigt die Tafel genau
-- dieses Ei mit allen Dinos und Grundchancen. Die Variante des Meteor-Eis ist fest (Ei-Farbe), die Seltenheit wie im Ei.
---------------------------------------------------------------------------
local METEOR_TAG = "MeteorLoot"

--- Höchstes offenes Münz-Ei (höchster Ei-Bonus, gleiche Regel wie der Server) oder nil.
function EggPreviewController.bestCoinEggId(): string?
	local bestId: string? = nil
	local bestBonus = -1
	for _, info in Eggs.list do
		if info.kind == "Coins" and Eggs.isUnlocked(localPlayer, info.id) then
			local bonus = Eggs.eggBonusOf(info.id) or 0
			if bonus > bestBonus then
				bestId, bestBonus = info.id, bonus
			end
		end
	end
	return bestId
end

-- Match the nearest actual meteor egg, even when two award the same coin-egg pool.
local function nearMeteorEgg(): Model?
	local character = localPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return nil end
	local nearest, distance = nil, METEOR_RADIUS * METEOR_RADIUS
	for _, model in game:GetService("CollectionService"):GetTagged(METEOR_TAG) do
		local key = model:GetAttribute("LootKey")
		if model:IsA("Model") and model:IsDescendantOf(workspace) and type(key) == "string" and key:sub(1, 4) == "Egg_" then
			local d = model:GetPivot().Position - root.Position
			local square = d.X * d.X + d.Z * d.Z
			if square <= distance and math.abs(d.Y) <= METEOR_RADIUS then
				nearest, distance = model, square
			end
		end
	end
	return nearest
end

local function meteorWatch()
	while true do
		task.wait(SETTINGS.checkEvery)
		if activePrompt then continue end
		local model = nearMeteorEgg()
		local id = if model then EggPreviewController.bestCoinEggId() else nil
		if model and id and not blocked() then
			meteorMode = true
			if target ~= model or currentEgg ~= id or not shown then
				EggPreviewController.show(id, model)
			end
		elseif meteorMode then
			meteorMode = false
			EggPreviewController.hide()
		end
	end
end

---------------------------------------------------------------------------
-- Lebenszyklus (Main.client.luau)
---------------------------------------------------------------------------
function EggPreviewController:Init() end

function EggPreviewController:Start()
	playerGui:GetAttributeChangedSignal("DinosaurrOverlayQuiet"):Connect(function()
		if playerGui:GetAttribute("DinosaurrOverlayQuiet") == true and ui then
			setShown(false)
			ui.holder.Visible = false
		end
	end)
	ProximityPromptService.PromptShown:Connect(function(prompt)
		onShown(prompt)
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt)
		onHidden(prompt)
	end)
	EggDiscoveries.start(function()
		if shown and ui then refreshDiscoveries(ui) end
	end)
	-- Egg access is independent of species discovery.
	WorldLock.onChanged(function()
		local u = ui
		if shown and u and currentEgg then
			layoutAccess(u, currentEgg)
		end
	end)
	task.spawn(watch)
	task.spawn(meteorWatch) -- 16.12.2026: Vorschau am Meteor-Ei
	-- 16.12.2026: Auto-Open-Knopf sofort neu, wenn der Server einen neuen Zustand meldet
	task.spawn(function()
		local draw = drawController()
		local signal = draw and draw.AutoChanged
		if signal and type(signal.Connect) == "function" then
			signal:Connect(function()
				refreshAuto()
			end)
		end
	end)
end

return EggPreviewController
