--!strict
--[[
	PlaytimeController – Spielzeit-Belohnungen (fast-paced 07.12.2026). Doku: docs/systeme/PlaytimeRewards.md.

	Der Client zeigt nur an. Zählen, Tageswechsel, Abhol-Fach und Vergeben macht PlaytimeService auf dem Server.

	- UI-Stil-Runde 08.12.2026 (Roblox-Simulator-Stil): rechte Spalte (links kommt die Menü-Leiste), eigenes
	  ScreenGui "PlaytimeRewards", DisplayOrder 13 im Menü-Band 10–19. Grosser runder Geschenk-Knopf 🎁 mit
	  Timer-Pille (Countdown zur nächsten Belohnung, "⏸" bei AFK, "🌙" bis zum neuen Tag). Abholbar: Knopf grün,
	  pulsiert, Zahl im Abzeichen, Pille "Abholen". Tippen öffnet das Belohnungs-Fenster in der Mitte: Fortschritt
	  "verdient / alle" gross, Tagesbalken, Kacheln je Belohnung (Icon, grosse Zahl: Minuten / Countdown /
	  "Abholen" / ✔), Abhol-Fach und Knopf "Abholen (N)". Kit-UI (UI/Kit, UI/Theme).
	- Lage: Client-Konstanten LAYOUT unten haben Vorrang vor Config/PlaytimeRewards.ui.anchor/position.
	- Der Countdown läuft lokal weiter; der Server schickt den Stand (Playtime.State) bei jeder Änderung und
	  alle `stateSyncSeconds`.
	- Meldungen (Kit.toast) und Sounds (SoundController, Plätze PlaytimeRewards.sounds), wenn eine Belohnung
	  bereit ist und wenn abgeholt wurde.
	- Eingaben (UserInputService) werden gedrosselt gemeldet: höchstens alle `activityReportSeconds` ein
	  Remote-Aufruf Playtime.Activity.

	Öffentlich (mit PUNKT):
	    PlaytimeController.getState(): { ... }?   letzter Stand vom Server
	    PlaytimeController.claim()                wie der Knopf "Abholen" (Abhol-Fach + alle bereiten)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local GuiService = game:GetService("GuiService")

local PlaytimeController = {}

local localPlayer = Players.LocalPlayer
local controllersFolder = script.Parent

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net: any = require(Shared:WaitForChild("Net") :: ModuleScript)
local PlaytimeRewards: any = require(Shared:WaitForChild("Config"):WaitForChild("PlaytimeRewards") :: ModuleScript)
local Kit: any = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Kit") :: ModuleScript)
local Theme: any = Kit.Theme

local SYSTEM = "Playtime"

local uiConfig: { [string]: any } = if type(PlaytimeRewards.ui) == "table" then PlaytimeRewards.ui else {}
local texts: { [string]: any } = if type(PlaytimeRewards.texts) == "table" then PlaytimeRewards.texts else {}
local sounds: { [string]: any } = if type(PlaytimeRewards.sounds) == "table" then PlaytimeRewards.sounds else {}

local REPORT_SECONDS = math.max(tonumber(PlaytimeRewards.activityReportSeconds) or 20, 5)
local REFRESH_SECONDS = math.max(tonumber(uiConfig.refreshSeconds) or 0.5, 0.1)

---------------------------------------------------------------------------
-- Hilfen
---------------------------------------------------------------------------

local function fill(template: any, values: { [string]: any }?): string
	if type(template) ~= "string" then
		return ""
	end
	local map = values or {}
	return (string.gsub(template, "{(%w+)}", function(key: string): string
		local value = map[key]
		if value == nil then
			return "{" .. key .. "}"
		end
		return tostring(value)
	end))
end

local function t(key: string, values: { [string]: any }?): string
	return fill(texts[key] or key, values)
end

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
	local ok, controller = pcall(require, module :: ModuleScript)
	if ok and type(controller) == "table" then
		controllerCache[name] = controller
		return controller
	end
	return nil
end

local function playSound(key: any)
	if type(key) ~= "string" or key == "" then
		return
	end
	local sound = getController("SoundController")
	if sound and type(sound.play) == "function" then
		pcall(sound.play, key)
	end
end

--- true, wenn der andere Controller meldet, dass sein Fenster offen ist.
local function controllerOpen(name: string): boolean
	local controller = getController(name)
	if controller and type(controller.isOpen) == "function" then
		local ok, open = pcall(controller.isOpen)
		return ok and open == true
	end
	return false
end

--- Remote über Shared.Net. Wartet beim ersten Mal bis zu 30 s: nur aus eigenem Thread aufrufen.
local function getRemote(kind: string, name: string): any
	local ok, remote = pcall(if kind == "func" then Net.func else Net.event, SYSTEM, name)
	if ok then
		return remote
	end
	warn(`[Playtime] Remote {SYSTEM}.{name} fehlt: {tostring(remote)}`)
	return nil
end

---------------------------------------------------------------------------
-- Zustand
---------------------------------------------------------------------------

local current: any = nil
local receivedAt = 0
local claimRemote: any = nil
local activityRemote: any = nil
local claiming = false

---------------------------------------------------------------------------
-- Lage und Grössen (UI-Stil-Runde 08.12.2026)
---------------------------------------------------------------------------

-- Neue Lage: rechte Spalte statt links (links kommt die Menü-Leiste). Diese Client-Konstanten haben VORRANG vor
-- Config/PlaytimeRewards.ui.anchor/position (dort steht noch die alte Lage links; die Config wird in dieser Runde
-- nicht geändert). Unterkante bei 42 % der Höhe; darunter (ab 45 %) liegt das Boost-HUD (MenuController/BoostHud).
-- Masse in virtuellen Pixeln (gleiche Skalierung wie die Kit-Menüs).
-- STUDIO-TEST: Lage auf PC und Handy prüfen: frei von Spielerliste (oben rechts), Boost-HUD darunter, Sprung-Knopf.
local LAYOUT = {
	anchor = Vector2.new(1, 1),
	position = UDim2.new(1, -12, 0.42, 0),
	width = 200, -- Spalte höchstens 200 virtuelle px breit
	button = 76, -- runder Geschenk-Knopf
	buttonCompact = 64,
	pillWidth = 96,
	pillHeight = 30,
	-- Belohnungs-Fenster (Mitte): Kacheln mit grossen Zahlen
	columns = 4,
	tileWidth = 84,
	tileHeight = 100,
	tileGap = 8,
	windowPad = 14,
	headerHeight = 52,
}

--- Icon je Belohnungs-Art (Icon-Name aus Config/UiIcons oder Emoji).
local KIND_ICONS: { [string]: string } = {
	Dino = "🦖",
	Potion = "potion",
	Currency = "currency",
	Boost = "boost",
}

--- Seltenheit der Dino-Belohnungen (für die Farbe der Kachel), aus der Config gelesen.
local rarityByMinutes: { [number]: string } = {}
if type(PlaytimeRewards.rewards) == "table" then
	for _, reward in PlaytimeRewards.rewards do
		if type(reward) == "table" and type(reward.minutes) == "number" and type(reward.rarity) == "string" then
			rarityByMinutes[reward.minutes] = reward.rarity
		end
	end
end

type Tile = {
	frame: Frame,
	stroke: UIStroke,
	circle: Frame,
	icon: GuiObject,
	value: TextLabel,
	caption: TextLabel,
}

type Ui = {
	gui: ScreenGui,
	root: Frame,
	scale: UIScale,
	column: Frame,
	giftHolder: Frame,
	giftPulse: UIScale,
	glow: Frame,
	gift: any, -- Kit.iconButton-Handle
	pill: TextButton,
	pillLabel: TextLabel,
	dim: TextButton,
	window: Frame,
	countLabel: TextLabel,
	multiplier: TextLabel,
	progress: any,
	statusLabel: TextLabel,
	grid: Frame,
	tiles: { Tile },
	tilesKey: string,
	mailboxLabel: TextLabel,
	claimButton: TextButton,
}

local ui: Ui? = nil
local listOpen = false
local pulsing = false
local pulseTweens: { Tween } = {}

---------------------------------------------------------------------------
-- Anzeige
---------------------------------------------------------------------------

--- true, wenn die Leiste gerade verdeckt bleiben soll (Kampf, offenes Fenster).
local function shouldHide(): boolean
	if localPlayer:GetAttribute("InBattle") == true then
		return true
	end
	if uiConfig.hideWhenWindowOpen == false then
		return false
	end
	-- Kit-Fenster (Inventar, Shop, ...) und Dialoge liegen in den Ebenen "windows"/"overlay" von DinoMenus.
	-- STUDIO-TEST: Leiste verschwindet bei offenem Fenster/Zieh-UI/Kampf und kommt danach wieder.
	local ok, open = pcall(function(): boolean
		for _, layerName in { "windows", "overlay" } do
			local layer = Kit.getLayer(layerName)
			for _, child in layer:GetChildren() do
				if child:IsA("GuiObject") and child.Visible then
					return true
				end
			end
		end
		return false
	end)
	if ok and open then
		return true
	end
	return controllerOpen("DrawUIController") or controllerOpen("BattleUIController")
end

--- Knopf pulsieren lassen (abholbar) bzw. anhalten.
local function setPulse(view: Ui, on: boolean)
	if on == pulsing then
		return
	end
	pulsing = on
	for _, tween in pulseTweens do
		tween:Cancel()
	end
	table.clear(pulseTweens)
	view.glow.Visible = on
	view.giftPulse.Scale = 1
	view.glow.Size = UDim2.fromScale(1.2, 1.2)
	view.glow.BackgroundTransparency = 0.7
	if on then
		local info = TweenInfo.new(0.55, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
		local grow = TweenService:Create(view.giftPulse, info, { Scale = 1.1 })
		local shine = TweenService:Create(view.glow, info, { Size = UDim2.fromScale(1.5, 1.5), BackgroundTransparency = 0.3 })
		grow:Play()
		shine:Play()
		table.insert(pulseTweens, grow)
		table.insert(pulseTweens, shine)
	end
end

--- Belohnungs-Fenster öffnen/schliessen (nur Anzeige).
local setListOpen: (open: boolean) -> ()

--- Kacheln neu bauen, wenn sich die Liste der Belohnungen geändert hat (Anzahl / Minuten).
local function ensureTiles(view: Ui, rewards: { any })
	local parts = {}
	for _, reward in rewards do
		table.insert(parts, tostring(if type(reward) == "table" then reward.minutes else "?"))
	end
	local key = table.concat(parts, ",")
	if key == view.tilesKey then
		return
	end
	view.tilesKey = key
	for _, tile in view.tiles do
		tile.frame:Destroy()
	end
	table.clear(view.tiles)
	local colors = Theme.colors
	for index, reward in rewards do
		local kind = if type(reward) == "table" then tostring(reward.kind) else ""
		local minutes = if type(reward) == "table" then tonumber(reward.minutes) or 0 else 0
		local rarity = rarityByMinutes[minutes]
		local circleColor: Color3 = if kind == "Dino" and rarity
			then Theme.rarityColor(rarity)
			elseif kind == "Potion" then colors.luck
			elseif kind == "Currency" then colors.currency
			elseif kind == "Boost" then colors.purple
			else colors.info
		local frame: Frame = Kit.new("Frame", {
			Name = "Tile" .. index,
			LayoutOrder = index,
			BackgroundColor3 = colors.panel,
			BackgroundTransparency = 0,
			corner = Theme.corner.m,
			gradient = Theme.gradients.panel,
		}, view.grid)
		local stroke: UIStroke = Kit.new("UIStroke", {
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			LineJoinMode = Enum.LineJoinMode.Round,
			Color = colors.outline,
			Thickness = Theme.strokeWidth.button,
		}, frame)
		local circle: Frame = Kit.new("Frame", {
			Name = "IconCircle",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 7),
			Size = UDim2.fromOffset(44, 44),
			BackgroundColor3 = circleColor,
			BackgroundTransparency = 0,
			corner = Theme.corner.round,
			stroke = { color = colors.outline, thickness = 2 },
			gradient = Theme.gradients.button,
		}, frame)
		local iconName = KIND_ICONS[kind] or "gift"
		local isName = string.match(iconName, "^%a+$") ~= nil
		local icon = Kit.icon({
			parent = circle,
			name = if isName then iconName else nil,
			emoji = if isName then nil else iconName,
			size = UDim2.fromScale(0.7, 0.7),
			position = UDim2.fromScale(0.5, 0.5),
			anchor = Vector2.new(0.5, 0.5),
			zIndex = 2,
		})
		local value: TextLabel = Kit.new("TextLabel", {
			Name = "Value",
			Position = UDim2.fromOffset(4, 54),
			Size = UDim2.new(1, -8, 0, 24),
			Text = "",
			TextScaled = true,
			Font = Theme.font.title,
			TextXAlignment = Enum.TextXAlignment.Center,
			textStroke = { color = colors.outline, thickness = 2 },
		}, frame)
		Kit.new("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 10 }, value)
		local caption: TextLabel = Kit.new("TextLabel", {
			Name = "Caption",
			Position = UDim2.fromOffset(4, 78),
			Size = UDim2.new(1, -8, 0, 19),
			Text = if type(reward) == "table" then tostring(reward.label or "") else "",
			TextScaled = true,
			TextWrapped = true,
			Font = Theme.font.bold,
			TextColor3 = colors.textDim,
			TextXAlignment = Enum.TextXAlignment.Center,
			textStroke = false,
		}, frame)
		Kit.new("UITextSizeConstraint", { MaxTextSize = 11, MinTextSize = 7 }, caption)
		table.insert(view.tiles, { frame = frame, stroke = stroke, circle = circle, icon = icon, value = value, caption = caption })
	end
	-- Höhe des Rasters (feste Kachelgrösse, LAYOUT.columns pro Reihe)
	local rows = math.max(math.ceil(#rewards / LAYOUT.columns), 1)
	view.grid.Size = UDim2.fromOffset(view.grid.Size.X.Offset, rows * LAYOUT.tileHeight + (rows - 1) * LAYOUT.tileGap)
end

--- Eine Kachel: abgeholt (✔, blass), bereit (grün, "Abholen"), nächste (Countdown), später (Minuten).
local function paintTile(tile: Tile, reward: any, s: any, seconds: number)
	local colors = Theme.colors
	local status = reward.status
	local minutes = tonumber(reward.minutes) or 0
	local faded = status == "claimed"
	if status == "claimed" then
		tile.frame.BackgroundColor3 = colors.panelDark
		tile.stroke.Color = colors.outline
		tile.value.Text = "✔"
		tile.value.TextColor3 = colors.success
	elseif status == "ready" then
		tile.frame.BackgroundColor3 = colors.success
		tile.stroke.Color = colors.outline
		tile.value.Text = t("claim")
		tile.value.TextColor3 = colors.text
	else
		tile.frame.BackgroundColor3 = colors.panel
		local isNext = type(s.nextMinutes) == "number" and s.nextMinutes == minutes
		if isNext then
			tile.value.Text = Kit.fmt.duration(math.max(minutes * 60 - seconds, 0))
			tile.value.TextColor3 = if s.afk == true then colors.warning else colors.currency
			tile.stroke.Color = colors.accent
		else
			tile.value.Text = `{minutes} Min`
			tile.value.TextColor3 = colors.text
			tile.stroke.Color = colors.outline
		end
	end
	tile.frame.BackgroundTransparency = if faded then 0.35 else 0
	tile.circle.BackgroundTransparency = if faded then 0.55 else 0
	local icon: any = tile.icon
	if icon:IsA("TextLabel") then
		icon.TextTransparency = if faded then 0.5 else 0
	elseif icon:IsA("ImageLabel") then
		icon.ImageTransparency = if faded then 0.5 else 0
	end
	tile.caption.TextTransparency = if faded then 0.4 else 0
end

--- Inhalt des offenen Belohnungs-Fensters.
local function renderWindow(view: Ui, s: any, seconds: number, elapsed: number, count: number, mailboxCount: number)
	local colors = Theme.colors
	local rewards: { any } = if type(s.rewards) == "table" then s.rewards else {}
	ensureTiles(view, rewards)

	-- Fortschritt des Tages: Sekunden bis zur letzten Belohnung, Zahl "verdient / alle" gross
	local last = rewards[#rewards]
	local lastSeconds = if type(last) == "table" and type(last.minutes) == "number" then last.minutes * 60 else 0
	local fraction = if lastSeconds > 0 then math.clamp(seconds / lastSeconds, 0, 1) else 0
	local done = (tonumber(s.claimedCount) or 0) + (tonumber(s.readyCount) or 0)
	view.countLabel.Text = t("progress", { done = done, total = tonumber(s.total) or #rewards })
	view.progress.set(fraction, "")
	view.progress.setColor(if s.afk == true then colors.warning elseif fraction >= 1 then colors.success else colors.accent)

	-- Gamepass "Spielzeit-Belohnungen ×2" (Shop-Ausbau 08.12.2026)
	local multiplier = tonumber(s.rewardMultiplier) or 1
	view.multiplier.Visible = multiplier > 1
	view.multiplier.Text = Kit.fmt.mult(multiplier)

	-- Status nur, wenn wichtig: Pause (AFK), alles abgeholt, aus
	local status = ""
	local statusColor = colors.textDim
	if s.enabled ~= true then
		status = t("disabled")
	elseif s.afk == true then
		status = t("paused")
		statusColor = colors.warning
	elseif type(s.nextMinutes) ~= "number" then
		local dayLeft = math.max((tonumber(s.dayEndsIn) or 0) - elapsed, 0)
		status = t("allDone") .. " " .. t("newDayIn", { time = Kit.fmt.duration(dayLeft) })
		statusColor = colors.success
	end
	view.statusLabel.Text = status
	view.statusLabel.TextColor3 = statusColor
	view.statusLabel.Visible = status ~= ""

	for index, tile in view.tiles do
		local reward = rewards[index]
		if type(reward) == "table" then
			paintTile(tile, reward, s, seconds)
		end
	end

	view.mailboxLabel.Visible = mailboxCount > 0
	view.mailboxLabel.Text = Theme.emoji("slots") .. " " .. t("mailbox", { count = mailboxCount })

	if not claiming then
		Kit.setButton(view.claimButton, {
			text = Theme.emoji("gift") .. " " .. (if count > 0 then t("claimCount", { count = count }) else t("claim")),
			enabled = count > 0,
		})
	end
end

local function render()
	local view = ui
	if view == nil then
		return
	end
	local s = current
	if type(s) ~= "table" or s.loaded ~= true then
		view.gui.Enabled = false
		return
	end
	local mailboxCount = tonumber(s.mailboxCount) or 0
	local visible = (s.enabled == true or mailboxCount > 0) and not shouldHide()
	view.gui.Enabled = visible
	if not visible then
		if listOpen then
			setListOpen(false)
		end
		return
	end

	local elapsed = os.clock() - receivedAt
	local seconds = (tonumber(s.seconds) or 0) + (if s.counting == true then elapsed else 0)
	local colors = Theme.colors
	local count = (tonumber(s.readyCount) or 0) + mailboxCount
	local claimable = count > 0

	-- Geschenk-Knopf: abholbar = grün, pulsiert, Zahl im Abzeichen
	view.gift.frame.BackgroundColor3 = if claimable then colors.success else colors.purple
	view.gift.setBadge(if claimable then tostring(count) else nil)
	setPulse(view, claimable)

	-- Timer-Pille: Countdown zur nächsten Belohnung
	local pillText: string
	local pillColor: Color3 = colors.panelDark
	if claimable then
		pillText = t("claim")
		pillColor = colors.success
	elseif s.enabled ~= true then
		pillText = "–"
	elseif type(s.nextMinutes) == "number" then
		local remaining = math.max(s.nextMinutes * 60 - seconds, 0)
		if s.afk == true then
			pillText = "⏸ " .. Kit.fmt.duration(remaining)
			pillColor = colors.warning
		else
			pillText = Kit.fmt.duration(remaining)
		end
	else
		local dayLeft = math.max((tonumber(s.dayEndsIn) or 0) - elapsed, 0)
		pillText = "🌙 " .. Kit.fmt.duration(dayLeft)
	end
	view.pillLabel.Text = pillText
	view.pill.BackgroundColor3 = pillColor

	if listOpen then
		renderWindow(view, s, seconds, elapsed, count, mailboxCount)
	end
end

setListOpen = function(open: boolean)
	local view = ui
	if view == nil or listOpen == open then
		return
	end
	listOpen = open
	view.dim.Visible = open
	if open then
		Kit.popIn(view.window)
		render()
		if UserInputService.GamepadEnabled then
			GuiService.SelectedObject = view.claimButton
		end
	elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(view.dim) then
		GuiService.SelectedObject = nil
	end
end

--- Welle C 08.12.2026: Meldungen zum Wochen-Champion (Bestenlisten) erkennt der Client am Anfang des Textes
--- (Config/Leaderboards weekly.texts.label, z. B. "Wochen-Champion! Platz 1 …" und beim Abholen
--- "Wochen-Champion: T-Rex (Legendär, Gold)"). Sie erscheinen gold, mit Pokal und länger.
local CHAMPION = {
	label = "Wochen-Champion",
	seconds = 9,
	emoji = "🏆",
}
do
	local module = Shared:WaitForChild("Config"):FindFirstChild("Leaderboards")
	if module and module:IsA("ModuleScript") then
		local ok, config = pcall(require, module :: ModuleScript)
		local label = if ok and type(config) == "table" and type(config.weekly) == "table" and type(config.weekly.texts) == "table"
			then config.weekly.texts.label
			else nil
		if type(label) == "string" and label ~= "" then
			CHAMPION.label = label
		end
	end
end

local function toastAll(list: any, kind: string)
	if type(list) ~= "table" then
		return
	end
	for _, message in list do
		if type(message) == "string" and message ~= "" then
			if string.sub(message, 1, #CHAMPION.label) == CHAMPION.label then
				local trophy = Theme.emoji("trophy")
				Kit.toast(`{if trophy ~= "" then trophy else CHAMPION.emoji} {message}`, "champion", CHAMPION.seconds)
			else
				Kit.toast(message, kind, 5)
			end
		end
	end
end

--- Neuer Stand vom Server (Playtime.State, GetState, Claim-Antwort).
local function applyState(s: any)
	if type(s) ~= "table" then
		return
	end
	current = s
	receivedAt = os.clock()
	toastAll(s.messages, "info") -- Tageswechsel, Abhol-Fach, Auslieferung beim Beitreten
	if type(s.newlyReady) == "table" and #s.newlyReady > 0 then
		for _, label in s.newlyReady do
			if type(label) == "string" then
				Kit.toast(t("ready", { label = label }), "info", 5)
			end
		end
		playSound(sounds.ready)
	end
	render()
end

--- Knopf "Abholen": Abhol-Fach und alle bereiten Belohnungen. Der Server prüft und vergibt.
function PlaytimeController.claim()
	local remote = claimRemote
	local view = ui
	if claiming or remote == nil then
		return
	end
	claiming = true
	if view then
		Kit.setButton(view.claimButton, { enabled = false })
	end
	task.spawn(function()
		local ok, response = pcall(function(): any
			return remote:InvokeServer("all")
		end)
		claiming = false
		if not ok or type(response) ~= "table" then
			Kit.toast(t("failed"), "error")
			playSound("error")
			render()
			return
		end
		local granted = if type(response.granted) == "table" then response.granted else {}
		toastAll(granted, "success")
		if response.ok == true and #granted > 0 then
			playSound(sounds.claim)
		end
		if response.code ~= "ok" and type(response.message) == "string" and response.message ~= "" then
			Kit.toast(response.message, if response.ok == true then "warning" else "error", 5)
			if response.ok ~= true then
				playSound("error")
			end
		end
		if type(response.state) == "table" then
			-- Meldungen stecken schon in `granted`
			response.state.messages = nil
			applyState(response.state)
		else
			render()
		end
	end)
end

--- Letzter Stand vom Server (nur Anzeige).
function PlaytimeController.getState(): any
	return current
end

---------------------------------------------------------------------------
-- Aufbau
---------------------------------------------------------------------------

local function build(): Ui
	Kit.getGui() -- legt DinoMenus an; damit stimmt Kit.getScale()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local colors = Theme.colors

	local gui = Instance.new("ScreenGui")
	gui.Name = "PlaytimeRewards"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- DisplayOrder-Regel (docs/SCHNITTSTELLEN.md): Menü-Band 10–19, 13 = Spielzeit-Leiste
	gui.DisplayOrder = tonumber(uiConfig.displayOrder) or 13
	gui.Enabled = false
	gui.Parent = playerGui

	local root: Frame = Kit.new("Frame", { Name = "Root", Size = UDim2.fromScale(1, 1) }, gui)
	local scale: UIScale = Kit.new("UIScale", {}, root)

	-- Rechte Spalte (LAYOUT hat Vorrang vor PlaytimeRewards.ui): runder Geschenk-Knopf, darunter die Timer-Pille
	local buttonSize = if Kit.isCompact() then LAYOUT.buttonCompact else LAYOUT.button
	local column: Frame = Kit.new("Frame", {
		Name = "Column",
		AnchorPoint = LAYOUT.anchor,
		Position = LAYOUT.position,
		Size = UDim2.fromOffset(LAYOUT.width, buttonSize + LAYOUT.pillHeight / 2 + 2),
	}, root)
	local giftHolder: Frame = Kit.new("Frame", {
		Name = "Gift",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(1, -LAYOUT.pillWidth / 2, 0, 0),
		Size = UDim2.fromOffset(buttonSize, buttonSize),
		ZIndex = 1,
	}, column)
	local giftPulse: UIScale = Kit.new("UIScale", { Name = "Pulse" }, giftHolder)
	local glow: Frame = Kit.new("Frame", {
		Name = "Glow",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1.2, 1.2),
		BackgroundColor3 = colors.success,
		BackgroundTransparency = 0.7,
		Visible = false,
		ZIndex = 1,
		corner = Theme.corner.round,
	}, giftHolder)
	local gift = Kit.iconButton({
		parent = giftHolder,
		name = "GiftButton",
		icon = "gift",
		color = colors.purple,
		size = buttonSize,
		zIndex = 2,
		onClick = function()
			setListOpen(not listOpen)
		end,
	})
	-- ganz rund (Kit.iconButton hat runde Ecken Theme.corner.l)
	local giftCorner = gift.frame:FindFirstChildOfClass("UICorner")
	if giftCorner then
		giftCorner.CornerRadius = UDim.new(0.5, 0)
	end
	local pill: TextButton = Kit.new("TextButton", {
		Name = "Timer",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -LAYOUT.pillWidth / 2, 0, buttonSize),
		Size = UDim2.fromOffset(LAYOUT.pillWidth, LAYOUT.pillHeight),
		BackgroundColor3 = colors.panelDark,
		BackgroundTransparency = 0,
		Text = "",
		ZIndex = 3,
		corner = Theme.corner.round,
		stroke = { color = colors.outline, thickness = Theme.strokeWidth.button },
		gradient = Theme.gradients.button,
		textStroke = false,
		onClick = function()
			setListOpen(not listOpen)
		end,
	}, column)
	local pillLabel: TextLabel = Kit.new("TextLabel", {
		Name = "Time",
		Size = UDim2.fromScale(1, 1),
		Text = "",
		TextScaled = true,
		Font = Theme.font.number,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 4,
		pad = { l = 6, r = 6, t = 2, b = 2 },
		textStroke = { color = colors.outline, thickness = 2 },
	}, pill)
	Kit.new("UITextSizeConstraint", { MaxTextSize = 19, MinTextSize = 10 }, pillLabel)

	-- Belohnungs-Fenster (Mitte, modal). Tippen auf die Abdunkelung schliesst es.
	local gridWidth = LAYOUT.columns * LAYOUT.tileWidth + (LAYOUT.columns - 1) * LAYOUT.tileGap + 2
	local windowWidth = gridWidth + 2 * LAYOUT.windowPad
	local dim: TextButton = Kit.new("TextButton", {
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = colors.overlay,
		BackgroundTransparency = 0.45,
		Text = "",
		Visible = false,
		Active = true,
		ZIndex = 10,
		textStroke = false,
	}, root)
	dim:SetAttribute("AutoClickSound", false) -- Hintergrund-Fänger: kein Klick-Sound
	dim.Activated:Connect(function()
		setListOpen(false)
	end)
	local window: Frame = Kit.new("Frame", {
		Name = "Window",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(windowWidth, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = colors.window,
		BackgroundTransparency = 0,
		Active = true, -- Klicks im Fenster schliessen es nicht
		corner = Theme.corner.l,
		stroke = { color = colors.outline, thickness = Theme.strokeWidth.window },
		gradient = Theme.sequence(Color3.new(1, 1, 1), Color3.fromRGB(170, 175, 195)),
		list = { dir = "V", gap = 0, ha = "Center" },
	}, dim)

	-- Titel-Band (wie Kit.window): oben rund, unten gerade, dunkle Linie
	local header: Frame = Kit.new("Frame", {
		Name = "Header",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, LAYOUT.headerHeight),
		BackgroundColor3 = colors.header,
		BackgroundTransparency = 0,
		corner = Theme.corner.l,
		gradient = Theme.sequence(Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 210)),
	}, window)
	Kit.new("Frame", {
		Name = "HeaderFill",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0.5, 0),
		BackgroundColor3 = colors.header,
		BackgroundTransparency = 0,
		gradient = Theme.sequence(Color3.fromRGB(228, 228, 233), Color3.fromRGB(200, 200, 210)),
	}, header)
	Kit.new("Frame", {
		Name = "HeaderLine",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		Size = UDim2.new(1, 0, 0, 3),
		BackgroundColor3 = colors.outline,
		BackgroundTransparency = 0,
		ZIndex = 2,
	}, header)
	local title: TextLabel = Kit.new("TextLabel", {
		Name = "Title",
		Position = UDim2.fromOffset(14, 4),
		Size = UDim2.new(1, -128, 1, -10),
		Text = Theme.emoji("gift") .. " " .. t("title"),
		TextScaled = true,
		Font = Theme.font.title,
		ZIndex = 2,
		textStroke = { color = colors.outline, thickness = 2.5 },
	}, header)
	Kit.new("UITextSizeConstraint", { MaxTextSize = 26, MinTextSize = 12 }, title)
	local multiplier: TextLabel = Kit.new("TextLabel", {
		Name = "Multiplier",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -60, 0.5, -1),
		Size = UDim2.fromOffset(54, 30),
		BackgroundColor3 = colors.currency,
		BackgroundTransparency = 0,
		Text = "",
		TextSize = 19,
		Font = Theme.font.number,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
		ZIndex = 3,
		corner = Theme.corner.round,
		stroke = { color = colors.outline, thickness = 2 },
		textStroke = { color = colors.outline },
	}, header)
	Kit.button({
		parent = header,
		name = "Close",
		text = "X",
		style = "danger",
		width = 42,
		height = 42,
		textSize = Theme.textSize.header,
		anchor = Vector2.new(1, 0.5),
		position = UDim2.new(1, -8, 0.5, -1),
		zIndex = 3,
		onClick = function()
			setListOpen(false)
		end,
	})

	-- Inhalt: Fortschritt gross, Status (nur wenn wichtig), Kacheln, Abhol-Fach, Abholen
	local body: Frame = Kit.new("Frame", {
		Name = "Body",
		LayoutOrder = 2,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		pad = { l = LAYOUT.windowPad, r = LAYOUT.windowPad, t = 12, b = LAYOUT.windowPad },
		list = { dir = "V", gap = 10, ha = "Center" },
	}, window)
	local progressRow: Frame = Kit.new("Frame", {
		Name = "ProgressRow",
		LayoutOrder = 1,
		Size = UDim2.new(1, 0, 0, 36),
	}, body)
	local countLabel: TextLabel = Kit.new("TextLabel", {
		Name = "Count",
		Size = UDim2.new(0, 96, 1, 0),
		Text = "",
		TextSize = 30,
		Font = Theme.font.number,
		TextXAlignment = Enum.TextXAlignment.Left,
		textStroke = { color = colors.outline, thickness = 2.5 },
	}, progressRow)
	local progress = Kit.progress({
		parent = progressRow,
		size = UDim2.new(1, -104, 0, 20),
		position = UDim2.new(0, 104, 0.5, -10),
		value = 0,
		color = colors.accent,
		text = "",
	})
	local statusLabel = Kit.label({
		parent = body,
		name = "Status",
		text = "",
		textSize = Theme.textSize.small,
		bold = true,
		align = "Center",
		layoutOrder = 2,
	})
	statusLabel.Visible = false
	local grid: Frame = Kit.new("Frame", {
		Name = "Grid",
		LayoutOrder = 3,
		Size = UDim2.fromOffset(gridWidth, LAYOUT.tileHeight),
	}, body)
	Kit.new("UIGridLayout", {
		CellSize = UDim2.fromOffset(LAYOUT.tileWidth, LAYOUT.tileHeight),
		CellPadding = UDim2.fromOffset(LAYOUT.tileGap, LAYOUT.tileGap),
		FillDirectionMaxCells = LAYOUT.columns,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
	}, grid)
	local mailboxLabel = Kit.label({
		parent = body,
		name = "Mailbox",
		text = "",
		textSize = Theme.textSize.body - 1,
		color = colors.currency,
		bold = true,
		align = "Center",
		wrap = false,
		layoutOrder = 4,
	})
	mailboxLabel.Visible = false
	local claimButton = Kit.button({
		parent = body,
		name = "Claim",
		text = Theme.emoji("gift") .. " " .. t("claim"),
		style = "success",
		size = UDim2.new(1, 0, 0, Theme.sizes.buttonHeight + 2),
		textSize = Theme.textSize.large + 1,
		layoutOrder = 5,
		enabled = false,
		onClick = function()
			PlaytimeController.claim()
		end,
	})

	local view: Ui = {
		gui = gui,
		root = root,
		scale = scale,
		column = column,
		giftHolder = giftHolder,
		giftPulse = giftPulse,
		glow = glow,
		gift = gift,
		pill = pill,
		pillLabel = pillLabel,
		dim = dim,
		window = window,
		countLabel = countLabel,
		multiplier = multiplier,
		progress = progress,
		statusLabel = statusLabel,
		grid = grid,
		tiles = {},
		tilesKey = "",
		mailboxLabel = mailboxLabel,
		claimButton = claimButton,
	}

	-- Gleiche Skalierung wie die Kit-Menüs (virtuelle Pixel); Knopf auf dem Handy etwas kleiner.
	local function rescale()
		local s = Kit.getScale()
		if type(s) ~= "number" or s <= 0 then
			s = 1
		end
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
		local size = if Kit.isCompact() then LAYOUT.buttonCompact else LAYOUT.button
		giftHolder.Size = UDim2.fromOffset(size, size)
		gift.frame.Size = UDim2.fromOffset(size, size)
		column.Size = UDim2.fromOffset(LAYOUT.width, size + LAYOUT.pillHeight / 2 + 2)
		pill.Position = UDim2.new(1, -LAYOUT.pillWidth / 2, 0, size)
	end
	Kit.onViewportChanged(function()
		rescale()
	end)
	rescale()
	return view
end

---------------------------------------------------------------------------
-- Eingaben melden (gedrosselt)
---------------------------------------------------------------------------

local lastActivitySent = -math.huge

local function reportActivity()
	local now = os.clock()
	if now - lastActivitySent < REPORT_SECONDS then
		return
	end
	local remote = activityRemote
	if remote == nil then
		return
	end
	lastActivitySent = now
	remote:FireServer()
end

local MOVE_INPUTS: { [Enum.UserInputType]: boolean } = {
	[Enum.UserInputType.MouseMovement] = true,
	[Enum.UserInputType.MouseWheel] = true,
	[Enum.UserInputType.Touch] = true,
	[Enum.UserInputType.Gamepad1] = true,
}

---------------------------------------------------------------------------
-- Lebenszyklus
---------------------------------------------------------------------------

function PlaytimeController:Init() end

function PlaytimeController:Start()
	local ok, built = pcall(build)
	if ok then
		ui = built
	else
		warn(`[Playtime] Leiste konnte nicht gebaut werden: {tostring(built)}`)
	end

	UserInputService.InputBegan:Connect(function()
		reportActivity()
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if MOVE_INPUTS[input.UserInputType] then
			reportActivity()
		end
	end)

	task.spawn(function()
		local stateRemote = getRemote("event", "State")
		if stateRemote then
			stateRemote.OnClientEvent:Connect(function(payload: any)
				local applied, err = pcall(applyState, payload)
				if not applied then
					warn(`[Playtime] State: {tostring(err)}`)
				end
			end)
		end
		activityRemote = getRemote("event", "Activity")
		claimRemote = getRemote("func", "Claim")
		local getState = getRemote("func", "GetState")
		if getState == nil then
			return
		end
		-- Erster Stand (danach kommen alle Änderungen als Playtime.State). Bei Fehler kurz erneut fragen.
		for _ = 1, 5 do
			local fetched, payload = pcall(function(): any
				return getState:InvokeServer()
			end)
			if fetched and type(payload) == "table" then
				applyState(payload)
				return
			end
			task.wait(5)
		end
	end)

	-- Lokaler Countdown
	task.spawn(function()
		while true do
			task.wait(REFRESH_SECONDS)
			local rendered, err = pcall(render)
			if not rendered then
				warn(`[Playtime] Anzeige: {tostring(err)}`)
				task.wait(5)
			end
		end
	end)
end

return PlaytimeController
