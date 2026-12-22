--!nonstrict
--[[
	MenuController/BoostHud.luau – Leiste "aktive Boosts" mit Restzeit (Shop-Ausbau 08.12.2026),
	Neubau Phase 2 UI 09.12.2026 (Neubau-Prompt "HUD": "Oben: aktive Boosts mit Restzeit").

	Gebaut mit dem neuen Baukasten (UIStyle/Kit) im Band "hud" (DisplayOrder 10, wie das HUD). Liste aus
	BoostInfo.activeAll(): Glück-Boosts des Servers (State "luck" `activeBoosts`: 2× Glück gratis, Glückstrank,
	Max-Glück, Server-Glück), Gratis-Zeit-Boosts der Spielzeit (Triple Open, Auto Open, Fast Open; Playtime-Stand
	`timeBoosts`) und der Sitzungs-Gamepass der 60-Min-Belohnung ("Sitzung", gilt bis zum Verlassen des Servers).
	Countdown läuft lokal (Server-Zeit, Util.secondsUntil in BoostInfo).

	BoostTile zeigt Symbol, Art und Restzeit. Die Leiste reserviert an beiden Seiten Platz für das HUD.
	Die letzte Kachel bündelt den Überlauf (+N) und das Glücks-Limit.
	- Ausgeblendet, wenn nichts läuft, im Kampf (Spieler-Attribut "InBattle") und solange ein Fenster des alten Kits
	  (ScreenGui "DinoMenus", gleiche DisplayOrder), das Zieh-Fenster oder die Kampf-Lobby offen ist.
	- Tippen auf einen Boost öffnet den Shop-Reiter "Tränke & Boosts".
	- Sounds (SoundController, Config/Monetization.sounds): boostStart, wenn ein Boost dazukommt, boostEnd, wenn einer
	  abläuft. Beim ersten Stand nach dem Beitreten kein Sound.
	- BoostHud.makePill bleibt unverändert (bisheriges Kit, für den Shop-Reiter "Tränke & Boosts").

	    local boostHud = BoostHud.new(ctx)
	    boostHud.refresh()
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Monetization = (function()
	local ok, result = pcall(function()
		return require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Monetization") :: ModuleScript)
	end)
	return if ok and type(result) == "table" then result else {}
end)()

local BoostInfo = require(script.Parent:WaitForChild("BoostInfo") :: ModuleScript)
local UIKit = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Kit") :: ModuleScript)
local BoostTile = require(script.Parent:WaitForChild("BoostTile") :: ModuleScript)
local TopLift = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("TopLift") :: ModuleScript) :: any
local GuiService = game:GetService("GuiService")

-- Masse in virtuellen Pixeln unterhalb der Roblox-Leiste. Seitlich Platz für
-- Menü, Gratis-Dino und den kompakten Meteor-Hinweis freihalten.
local SETTINGS = {
	desktop = { size = Vector2.new(164, 54), gap = 12, side = 220, max = 6 },
	-- 22.12.2026 (Wunsch des Nutzers): am Handy ganz oben neben den Roblox-Knöpfen, kleiner, und immer ALLE (statt 2 und "+3").
	-- Passt eine Reihe auch mit minScale nicht, gibt es mehrere.
	touch = { size = Vector2.new(124, 44), gap = 7, max = 24, maxScale = 0.72, minScale = 0.56 },
	top = 10,
	scale = 0.82, -- 19.12.2026 (Wunsch des Nutzers: "Tränke-Boosts ein bisschen kleiner"): vorher 1
	refreshSeconds = 0.5,
	hideWhenWindowOpen = true,
}

local BoostHud = {}

--- Eine Boost-Pille (UI-Stil-Runde 08.12.2026): Kit.statPill mit Icon-Kreis in der Boost-Farbe, kleiner Faktor-Marke
--- ("×2") unten am Kreis und grosser Restzeit. Für das bisherige Shop-Kit.
--- opts: parent, width, height, layoutOrder, name, onClick.
--- Rückgabe: { frame, pill, mult, set = function(boost) (Eintrag aus BoostInfo.active()), setSize = function(w, h) }.
function BoostHud.makePill(Kit, Theme, opts)
	local pill = Kit.statPill({
		parent = opts.parent,
		name = opts.name or "Boost",
		icon = "boost",
		text = "",
		color = Theme.colors.info,
		width = opts.width or 160,
		height = opts.height or Theme.sizes.hudPillHeight,
		layoutOrder = opts.layoutOrder or 0,
		onClick = opts.onClick,
	})
	local mult = Kit.new("TextLabel", {
		Name = "Mult",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 1, -3),
		Size = UDim2.fromOffset(0, 17),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0,
		Text = "",
		TextSize = Theme.textSize.tiny + 1,
		Font = Theme.font.title,
		TextColor3 = Theme.colors.text,
		TextXAlignment = Enum.TextXAlignment.Center,
		ZIndex = 5,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 1.5 },
		pad = { l = 4, r = 4 },
	}, pill.circle)
	local entry = { frame = pill.frame, pill = pill, mult = mult, iconName = "boost" }

	--- Icon im Kreis tauschen (Kit.icon legt ein Kind "Icon" an: TextLabel mit Emoji oder ImageLabel).
	local function setIcon(iconName: string)
		if entry.iconName == iconName then
			return
		end
		entry.iconName = iconName
		local old = pill.circle:FindFirstChild("Icon")
		if old then
			old:Destroy()
		end
		Kit.icon({
			parent = pill.circle,
			name = iconName,
			size = UDim2.fromScale(0.7, 0.7),
			position = UDim2.fromScale(0.5, 0.5),
			anchor = Vector2.new(0.5, 0.5),
			zIndex = 3,
		})
	end

	function entry.set(boost)
		local iconName, colorKey = BoostInfo.look(boost.id)
		setIcon(iconName)
		pill.setColor(Theme.colors[colorKey] or Theme.colors.info)
		pill.setText(Kit.fmt.duration(boost.remaining))
		mult.Text = boost.multiplierText or ""
		mult.Visible = mult.Text ~= ""
		pill.frame:SetAttribute("BoostLabel", boost.label) -- Name (Anzeige zeigt nur das Icon)
	end
	function entry.setSize(width: number, height: number)
		pill.frame.Size = UDim2.fromOffset(width, height)
	end
	return entry
end

-- Die quadratische Zusammenfassung nur dann einrechnen, wenn sie nötig ist.
-- Eine schmale Ansicht behält mindestens einen Timer und passt die Gruppe ein.
local function fitRow(layout, width: number, total: number, capped: boolean)
	local size, gap = layout.size, layout.gap
	local available = width - 2 * math.min(layout.side, width * 0.39)
	local step = size.X + gap
	local count = math.clamp(math.floor((available + gap) / step), 1, math.min(layout.max, total))
	local summary = capped or count < total
	if summary then
		count = math.clamp(math.floor((available - size.Y) / step), 1, count)
	end
	local used = count * step - gap + (if summary then size.Y + gap else 0)
	return count, used, math.min(1, available / used)
end

--- Handy und Tablet: Reihen, Massstab und Platz (virtuell) für alle Kacheln zwischen den Roblox-Knöpfen.
local function fitTouch(mode, root: GuiObject, total: number, capped: boolean)
	local s = math.max(UIKit.getScale(), 0.01)
	local view = UIKit.getViewport()
	local left, right = 0, view.X
	local lift = TopLift.raw() / s
	if lift > 0 then
		local ok, inset = pcall(function()
			return (GuiService :: any).TopbarInset
		end)
		if ok and typeof(inset) == "Rect" and inset.Width > 0 then
			left = math.max(left, (inset.Min.X - root.AbsolutePosition.X) / s)
			right = math.min(right, (inset.Max.X - root.AbsolutePosition.X) / s)
		end
	end
	local available = math.max(right - left - 12, mode.size.X * mode.minScale)
	local step = mode.size.X + mode.gap
	local extra = if capped then mode.size.Y + mode.gap else 0
	local rows = 1
	local perRow, scale = total, 0
	while true do
		perRow = math.ceil(total / rows)
		scale = math.min(mode.maxScale, available / (perRow * step - mode.gap + extra))
		if scale >= mode.minScale or perRow <= 1 then
			break
		end
		rows += 1
	end
	return {
		width = perRow * step - mode.gap + extra + 1,
		height = rows * (mode.size.Y + mode.gap) - mode.gap,
		scale = scale,
		x = (left + right) / 2,
		y = 2 - lift,
	}
end

function BoostHud.new(ctx)
	local OldKit = ctx.Kit -- Fenster-Ebenen des alten Kits (Sichtbarkeit)
	local State = ctx.State
	local Theme = UIKit.Theme
	local C = Theme.colors

	local localPlayer = Players.LocalPlayer
	local sounds = if type(Monetization.sounds) == "table" then Monetization.sounds else {}

	local handle = {}
	local alive = true
	local known: { [string]: boolean } = {}
	local primed = false

	local root = UIKit.screen("hud")
	local holder: Frame = UIKit.new("Frame", {
		Name = "ActiveBoosts",
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 3,
	}, root)

	local bar, fit, layout
	local tiles = {}
	local more, countText, limitText

	local function openShop()
		ctx.callController("PlaytimeController", "close")
		ctx.open("Shop", { tab = "boosts" })
	end

	local function buildRow(mode)
		if bar then
			bar:Destroy()
			table.clear(tiles)
		end
		layout = mode
		local h = mode.size.Y
		bar = UIKit.new("Frame", {
			Name = "Bar",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, SETTINGS.top),
			ZIndex = 3,
			list = { dir = "H", gap = mode.gap, ha = "Center", va = "Center" },
		}, holder)
		fit = UIKit.new("UIScale", { Name = "Fit" }, bar)
		local flow = bar:FindFirstChildOfClass("UIListLayout")
		if flow then
			flow.Wraps = mode == SETTINGS.touch
		end

		-- Überlauf und Limit teilen sich ein festes Tippziel. Beide Hinweise
		-- öffnen die Erklärungen im selben Shop-Reiter wie die aktiven Timer.
		more = UIKit.new("TextButton", {
			Name = "More",
			Size = UDim2.fromOffset(h, h),
			LayoutOrder = mode.max + 1,
			BackgroundColor3 = C.white,
			ZIndex = 3,
			corner = Theme.corner.card,
			stroke = { color = C.outline, thickness = Theme.stroke.button },
			gradient = { top = C.fieldStroke, bottom = C.panelTop },
			textStroke = false,
		}, bar)
		more:SetAttribute("AutoClickSound", false)
		local face = UIKit.new("Frame", {
			Name = "Face",
			Position = UDim2.fromOffset(2, 2),
			Size = UDim2.new(1, -4, 1, -4),
			BackgroundColor3 = C.white,
			corner = Theme.corner.card - 2,
			gradient = { top = C.panelTop, bottom = C.panelBottom },
			list = { ha = "Center", va = "Center" },
		}, more)
		limitText = UIKit.text({
			Name = "Capped",
			text = "LIMIT",
			font = "title",
			size = math.round(h * 0.29),
			color = Theme.buttons.amber.top,
			Size = UDim2.new(1, -4, 0, math.round(h * 0.34)),
			TextScaled = true,
			LayoutOrder = 1,
		}, face)
		countText = UIKit.text({
			Name = "Count",
			font = "number",
			size = math.round(h * 0.49),
			Size = UDim2.new(1, -4, 0, math.round(h * 0.51)),
			TextScaled = true,
			LayoutOrder = 2,
		}, face)
		UIKit.fx.interactive(more, more, nil)
		more.Activated:Connect(function()
			UIKit.sound("click")
			openShop()
		end)
	end

	---------------------------------------------------------------------------
	-- Sichtbarkeit
	---------------------------------------------------------------------------
	local function controllerOpen(name: string): boolean
		local controller = ctx.getController(name)
		if controller and type(controller.isOpen) == "function" then
			local ok, open = pcall(controller.isOpen)
			return ok and open == true
		end
		return false
	end

	local gui = localPlayer:WaitForChild("PlayerGui")
	local focusFlags = { "DinosaurrOverlayQuiet", "DinosaurrEggPreview", "DinosaurrMeteorHeadline",
		"DinosaurrAnnouncementActive", "DinosaurrDrawInset", "DinosaurrPortalGuide",
		"DinosaurrRewardReady" } -- 22.12.2026: "REWARD READY!" steht an derselben Stelle (PlaytimeController)
	local function shouldHide(): boolean
		for _, attribute in focusFlags do
			if gui:GetAttribute(attribute) then return true end
		end
		if localPlayer:GetAttribute("InBattle") == true then
			return true
		end
		if not SETTINGS.hideWhenWindowOpen then
			return false
		end
		local ok, open = pcall(function(): boolean
			for _, layerName in { "windows", "overlay" } do
				local layer = OldKit.getLayer(layerName)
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

	local function playSound(key: any)
		if type(key) == "string" and key ~= "" then
			ctx.callController("SoundController", "play", key)
		end
	end

	---------------------------------------------------------------------------
	-- Anzeige
	---------------------------------------------------------------------------
	function handle.refresh()
		if not alive then
			return
		end
		local list = BoostInfo.activeAll()

		-- Sounds: neuer Boost / Boost abgelaufen (nicht beim ersten Stand)
		local now: { [string]: boolean } = {}
		for _, boost in list do
			now[boost.id] = true
		end
		if primed then
			local started, ended = false, false
			for id in now do
				if not known[id] then
					started = true
				end
			end
			for id in known do
				if not now[id] then
					ended = true
				end
			end
			if started then
				playSound(sounds.boostStart)
			elseif ended then
				playSound(sounds.boostEnd)
			end
		end
		known = now
		if State.get("luck") ~= nil then
			primed = true
		end

		local visible = #list > 0 and not shouldHide()
		holder.Visible = visible
		if not visible then
			return
		end
		local mode = if UIKit.isTouch() then SETTINGS.touch else SETTINGS.desktop
		if mode ~= layout then
			buildRow(mode)
		end
		local capped = BoostInfo.capped()
		local count = 0
		if mode == SETTINGS.touch then
			count = math.min(#list, mode.max)
			local spot = fitTouch(mode, root, count, capped)
			bar.Size = UDim2.fromOffset(spot.width, spot.height)
			bar.Position = UDim2.fromOffset(spot.x, spot.y)
			fit.Scale = spot.scale
		else
			local width, scale
			count, width, scale = fitRow(mode, UIKit.getViewport().X, #list, capped)
			bar.Size = UDim2.fromOffset(width, mode.size.Y)
			fit.Scale = scale * SETTINGS.scale
		end
		for index = #tiles + 1, count do
			tiles[index] = BoostTile.new(bar, index, mode.size, openShop)
		end
		for index, tile in tiles do
			tile.frame.Visible = index <= count
			if index <= count then
				tile.set(list[index])
			end
		end
		local extra = #list - count
		more.Visible = extra > 0 or capped
		limitText.Visible = capped
		countText.Visible = extra > 0
		countText.Text = `+{extra}`
	end

	local signals = {}
	for _, attribute in focusFlags do
		table.insert(signals, gui:GetAttributeChangedSignal(attribute):Connect(handle.refresh))
	end
	local disconnectViewport = UIKit.onViewport(handle.refresh)
	function handle.destroy()
		alive = false
		disconnectViewport()
		for _, signal in signals do signal:Disconnect() end
		holder:Destroy()
	end

	State.on("luck", function()
		handle.refresh()
	end)
	State.on("monetization", function()
		handle.refresh()
	end)
	task.spawn(function()
		while alive do
			task.wait(SETTINGS.refreshSeconds)
			local ok, err = pcall(handle.refresh)
			if not ok then
				warn(`[Menü] Boost-Leiste: {err}`)
				task.wait(5)
			end
		end
	end)
	handle.refresh()
	return handle
end

return BoostHud
