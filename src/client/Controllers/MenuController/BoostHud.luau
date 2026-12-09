--!nonstrict
--[[
	MenuController/BoostHud.luau – Leiste "aktive Boosts" mit Restzeit (Shop-Ausbau 08.12.2026),
	Neubau Phase 2 UI 09.12.2026 (Neubau-Prompt "HUD": "Oben: aktive Boosts mit Restzeit").

	Gebaut mit dem neuen Baukasten (UIStyle/Kit) im Band "hud" (DisplayOrder 10, wie das HUD). Liste aus
	BoostInfo.activeAll(): Glück-Boosts des Servers (State "luck" `activeBoosts`: 2× Glück gratis, Glückstrank,
	Max-Glück, Server-Glück), Gratis-Zeit-Boosts der Spielzeit (Triple Open, Auto Open, Fast Open; Playtime-Stand
	`timeBoosts`) und der Sitzungs-Gamepass der 60-Min-Belohnung ("Sitzung", gilt bis zum Verlassen des Servers).
	Countdown läuft lokal (Server-Zeit, Util.secondsUntil in BoostInfo).

	Lage (virtuelle Pixel):
	  PC     oben Mitte, Pillen nebeneinander (SETTINGS.pill, höchstens SETTINGS.maxPills, Rest als "+N").
	  Touch  oben rechts (oben links stehen Glück und Währungen, unten links liegt der Joystick), höchstens
	         SETTINGS.maxPillsTouch Pillen + "+N".
	Jede Pille: runder Icon-Kreis in der Boost-Farbe (ragt links hinaus), grosse Restzeit, kleine Faktor-Marke ("×2").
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

-- Offene Werte (Standard, leicht änderbar). Masse in virtuellen Pixeln.
local SETTINGS = {
	--- Grösse einer Pille (Breite inkl. Icon-Kreis) und Abstand.
	pill = Vector2.new(124, 40),
	pillTouch = Vector2.new(92, 34),
	gap = 8,
	gapTouch = 6,
	--- Abstand zum oberen Rand (unter der Roblox-Leiste).
	top = 8,
	--- So viele Boosts als Pille, der Rest als "+N".
	maxPills = 6,
	-- STUDIO-TEST: auf dem Handy mit 3 Pillen prüfen (Platz neben Glück/Münzen/Fossilien oben links).
	maxPillsTouch = 2,
	--- Aktualisierung des Countdowns (Sekunden).
	refreshSeconds = 0.5,
	--- Ausblenden, solange ein Fenster des alten Kits offen ist.
	hideWhenWindowOpen = true,
	--- Text statt Restzeit für den Sitzungs-Gamepass (gilt bis zum Verlassen des Servers).
	sessionText = "Sitzung",
}

--- Farbe je Farb-Schlüssel aus BoostInfo.look (Schlüssel des bisherigen Themes) -> Paar im neuen Theme.
local COLOR_PAIRS = {
	luck = "confirm",
	purple = "robux",
	accent = "amber",
	info = "info",
}

local BoostHud = {}

--- Eine Boost-Pille (UI-Stil-Runde 08.12.2026): Kit.statPill mit Icon-Kreis in der Boost-Farbe, kleiner Faktor-Marke
--- ("×2") unten am Kreis und grosser Restzeit. Gemeinsam für diese HUD-Leiste und den Shop-Reiter "Tränke & Boosts".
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

--- Restzeit kurz: 75 -> "1:15", 3700 -> "1:01:40".
local function duration(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	local h = s // 3600
	local m = (s % 3600) // 60
	local sec = s % 60
	if h > 0 then
		return string.format("%d:%02d:%02d", h, m, sec)
	end
	return string.format("%d:%02d", m, sec)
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
	local modeKey = ""

	local root = UIKit.screen("hud")
	local holder: Frame = UIKit.new("Frame", {
		Name = "ActiveBoosts",
		Size = UDim2.fromScale(1, 1),
		Visible = false,
		ZIndex = 3,
	}, root)

	local bar: Frame? = nil
	local pills = {}
	local more: Frame? = nil
	local moreText: TextLabel? = nil
	local capped: Frame? = nil

	local function openShop()
		ctx.callController("PlaytimeController", "close")
		ctx.open("Shop", { tab = "boosts" })
	end

	--- Eine Pille: Icon-Kreis links (ragt hinaus), Restzeit, Faktor-Marke unten am Kreis.
	local function makePill(parent: Instance, index: number, size: Vector2)
		local h = size.Y
		local circleSize = h + 6
		local frame: TextButton = UIKit.new("TextButton", {
			Name = "Boost" .. index,
			Text = "",
			AutoButtonColor = false,
			Size = UDim2.fromOffset(size.X - circleSize * 0.2, h),
			LayoutOrder = index,
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0,
			Visible = false,
			ZIndex = 3,
			corner = Theme.corner.round,
			stroke = { color = C.outline, thickness = Theme.stroke.button },
			gradient = { top = C.panelTop, bottom = C.field },
			textStroke = false,
		}, parent)
		frame:SetAttribute("AutoClickSound", false)
		local circle: Frame = UIKit.new("Frame", {
			Name = "Circle",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, circleSize * 0.3, 0.5, 0),
			Size = UDim2.fromOffset(circleSize, circleSize),
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0,
			ZIndex = 4,
			corner = Theme.corner.round,
			stroke = { color = C.outline, thickness = Theme.stroke.button },
		}, frame)
		local circleGradient = UIKit.new("UIGradient", { Rotation = 90 }, circle)
		local timeLabel: TextLabel = UIKit.text({
			Name = "Time",
			text = "",
			font = "number",
			size = math.floor(h * 0.5),
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, circleSize * 0.8 + 4, 0.5, 0),
			Size = UDim2.new(1, -(circleSize * 0.8 + 10), 1, 0),
			TextScaled = true,
			ZIndex = 5,
		}, frame)
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = math.floor(h * 0.5)
		limit.MinTextSize = 9
		limit.Parent = timeLabel
		local mult: Frame = UIKit.new("Frame", {
			Name = "Mult",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, -2),
			Size = UDim2.fromOffset(0, math.floor(h * 0.42)),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = C.field,
			BackgroundTransparency = 0,
			ZIndex = 7,
			corner = Theme.corner.round,
			stroke = { color = C.outline, thickness = 2 },
			pad = { l = 4, r = 4 },
		}, circle)
		local multText: TextLabel = UIKit.text({
			Name = "Text",
			text = "",
			font = "title",
			size = math.floor(h * 0.32),
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			ZIndex = 8,
		}, mult)
		UIKit.fx.interactive(frame, frame, nil)
		frame.Activated:Connect(function()
			UIKit.sound("click")
			openShop()
		end)

		local entry = { frame = frame, iconName = "", colorKey = "" }
		function entry.set(boost)
			local iconName, colorKey = BoostInfo.look(boost.id)
			if entry.iconName ~= iconName then
				entry.iconName = iconName
				local old = circle:FindFirstChild("Icon")
				if old then
					old:Destroy()
				end
				UIKit.icon(iconName, math.floor(circleSize * 0.66), circle, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.45),
					ZIndex = 6,
				})
			end
			if entry.colorKey ~= colorKey then
				entry.colorKey = colorKey
				local pair = Theme.buttons[COLOR_PAIRS[colorKey] or "info"] or Theme.buttons.info
				circleGradient.Color = Theme.sequence(pair)
			end
			local remaining = tonumber(boost.remaining) or 0
			timeLabel.Text = if remaining < 0 then SETTINGS.sessionText else duration(remaining)
			multText.Text = boost.multiplierText or ""
			mult.Visible = multText.Text ~= ""
			frame:SetAttribute("BoostLabel", boost.label) -- Name (Anzeige zeigt nur das Icon)
		end
		return entry
	end

	--- Baut die Leiste (neu), wenn sich die Art (PC/Touch, kompakt) geändert hat.
	local function rebuildIfNeeded()
		local touch = UIKit.isTouch()
		local key = `{touch}:{UIKit.isCompact()}`
		if key == modeKey and bar ~= nil then
			return
		end
		modeKey = key
		if bar then
			bar:Destroy()
		end
		table.clear(pills)
		local size = if touch then SETTINGS.pillTouch else SETTINGS.pill
		local gap = if touch then SETTINGS.gapTouch else SETTINGS.gap
		local margin = Theme.device.margin
		local newBar: Frame = UIKit.new("Frame", {
			Name = "Bar",
			AnchorPoint = if touch then Vector2.new(1, 0) else Vector2.new(0.5, 0),
			Position = if touch
				then UDim2.new(1, -margin, 0, SETTINGS.top)
				else UDim2.new(0.5, 0, 0, SETTINGS.top),
			Size = UDim2.fromOffset(0, size.Y + 6),
			AutomaticSize = Enum.AutomaticSize.X,
			ZIndex = 3,
			-- Platz links für den hinausragenden Icon-Kreis der ersten Pille
			pad = { l = math.ceil((size.Y + 6) * 0.2), t = 3 },
			list = { dir = "H", gap = gap + math.ceil((size.Y + 6) * 0.2), ha = "Center", va = "Center" },
		}, holder)
		bar = newBar
		local count = if touch then SETTINGS.maxPillsTouch else SETTINGS.maxPills
		for index = 1, count do
			pills[index] = makePill(newBar, index, size)
		end
		-- Mehr Boosts als Pillen: "+N"
		local moreFrame: Frame = UIKit.new("Frame", {
			Name = "More",
			Size = UDim2.fromOffset(0, math.floor(size.Y * 0.7)),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = count + 1,
			BackgroundColor3 = C.field,
			BackgroundTransparency = 0.1,
			Visible = false,
			ZIndex = 3,
			corner = Theme.corner.round,
			stroke = { color = C.outline, thickness = 2 },
			pad = { l = 8, r = 8 },
		}, newBar)
		moreText = UIKit.text({
			Name = "Text",
			text = "",
			font = "title",
			size = math.floor(size.Y * 0.42),
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			ZIndex = 4,
		}, moreFrame)
		more = moreFrame
		-- Deckel erreicht (Luck.stacking.maxBoostProduct): gelbe Marke "⚠"
		local cappedFrame: Frame = UIKit.new("Frame", {
			Name = "Capped",
			Size = UDim2.fromOffset(0, math.floor(size.Y * 0.7)),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = count + 2,
			BackgroundColor3 = C.white,
			BackgroundTransparency = 0,
			Visible = false,
			ZIndex = 3,
			corner = Theme.corner.round,
			stroke = { color = C.outline, thickness = 2 },
			gradient = Theme.buttons.amber,
			pad = { l = 8, r = 8 },
		}, newBar)
		UIKit.text({
			Name = "Text",
			text = if touch then "⚠ Deckel" else "⚠ Deckel erreicht",
			font = "title",
			size = math.floor(size.Y * 0.36),
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			ZIndex = 4,
		}, cappedFrame)
		capped = cappedFrame
		-- Kein Tooltip: die Erklärung (BoostInfo.cappedText) steht im Shop-Reiter "Tränke & Boosts".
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

	--- true, wenn die Leiste gerade verdeckt bleiben soll (Kampf, offenes Fenster des alten Kits, Ziehen, Kampf-Lobby).
	local function shouldHide(): boolean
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
		rebuildIfNeeded()
		for index, entry in pills do
			local boost = list[index]
			entry.frame.Visible = boost ~= nil
			if boost then
				entry.set(boost)
			end
		end
		local extra = #list - #pills
		if more and moreText then
			more.Visible = extra > 0
			moreText.Text = `+{extra}`
		end
		if capped then
			capped.Visible = BoostInfo.capped()
		end
	end

	function handle.destroy()
		alive = false
		holder:Destroy()
	end

	UIKit.onViewport(function()
		if alive then
			rebuildIfNeeded()
			task.defer(handle.refresh)
		end
	end)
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
	rebuildIfNeeded()
	handle.refresh()
	return handle
end

return BoostHud
