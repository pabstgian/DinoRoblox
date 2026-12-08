--!nonstrict
--[[
	MenuController/BoostHud.luau – kleine Leiste "aktive Boosts" mit Restzeit (Shop-Ausbau 08.12.2026).

	Eigenes ScreenGui "ActiveBoosts", DisplayOrder Config/Monetization `ui.boostHudDisplayOrder` (14, Menü-Band 10–19,
	docs/SCHNITTSTELLEN.md). Liste aus der Glück-Aufschlüsselung des Servers (`activeBoosts`, State "luck" =
	Draw.LuckUpdate / Draw.GetLuck) über BoostInfo.luau; Server-Glück gilt für alle und steht dort auch drin.
	Countdown läuft lokal (Server-Zeit, Util.secondsUntil).

	UI-Stil-Runde 08.12.2026 (Roblox-Stil): rechte Spalte, unter der Spielzeit-Belohnung (die liegt mit AnchorPoint (1,1)
	bei (1,-12, 0.42,0)). Die Boosts beginnen bei (1,-12, 0.45,0), AnchorPoint (1,0), höchstens 200 virtuelle px breit
	(kompakt 172). Jeder Boost ist eine Pille (Kit.statPill): runder Icon-Kreis in der Boost-Farbe mit kleiner
	Faktor-Marke ("×2") und grosse Restzeit. Links (Menü-Leiste) und oben Mitte (Pillen) bleiben frei.
	- Ausgeblendet, wenn nichts läuft, im Kampf (Spieler-Attribut "InBattle") und solange ein Menü-Fenster, das
	  Zieh-Fenster oder die Kampf-Lobby offen ist (wie die Spielzeit-Leiste).
	- Tippen auf einen Boost öffnet den Shop-Reiter "Tränke & Boosts".
	- Sounds (SoundController, Config/Monetization.sounds): boostStart, wenn ein Boost dazukommt, boostEnd, wenn einer
	  abläuft. Beim ersten Stand nach dem Beitreten kein Sound.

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

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	--- Lage (abgestimmt mit der Spielzeit-Belohnung): rechte Spalte, Oberkante bei 45 % der Höhe.
	-- STUDIO-TEST: auf PC und Handy prüfen: frei von Spielerliste (oben rechts), Sprung-Knopf (unten rechts),
	-- Spielzeit-Belohnung darüber (endet bei 42 %) und Menü-Leiste links.
	anchor = Vector2.new(1, 0),
	position = UDim2.new(1, -12, 0.45, 0),
	width = 200,
	widthCompact = 172,
	--- Höhe einer Boost-Pille und Abstand (virtuelle Pixel).
	rowHeight = 42,
	rowHeightCompact = 38,
	gap = 8,
	--- So viele Boosts als Pille, der Rest als "+N".
	maxRows = 5,
	--- Aktualisierung des Countdowns (Sekunden).
	refreshSeconds = 0.5,
	--- Wie die Spielzeit-Leiste: ausblenden, solange ein Fenster offen ist.
	hideWhenWindowOpen = true,
	--- Ersatz-DisplayOrder, falls Config/Monetization.ui fehlt.
	displayOrder = 14,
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

function BoostHud.new(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local State = ctx.State

	local localPlayer = Players.LocalPlayer
	local uiConfig = if type(Monetization.ui) == "table" then Monetization.ui else {}
	local sounds = if type(Monetization.sounds) == "table" then Monetization.sounds else {}

	local handle = {}
	local alive = true
	local known: { [string]: boolean } = {}
	local primed = false

	Kit.getGui() -- legt DinoMenus an; damit stimmt Kit.getScale()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ActiveBoosts"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- DisplayOrder-Regel (docs/SCHNITTSTELLEN.md): Menü-Band 10–19, 14 = aktive Boosts
	gui.DisplayOrder = tonumber(uiConfig.boostHudDisplayOrder) or SETTINGS.displayOrder
	gui.Enabled = false
	gui.Parent = localPlayer:WaitForChild("PlayerGui")

	local root = Kit.new("Frame", { Name = "Root", Size = UDim2.fromScale(1, 1) }, gui)
	local scale = Kit.new("UIScale", {}, root)

	local function panelWidth(): number
		return if Kit.isCompact() then SETTINGS.widthCompact else SETTINGS.width
	end
	local function rowHeight(): number
		return if Kit.isCompact() then SETTINGS.rowHeightCompact else SETTINGS.rowHeight
	end

	local function openShop()
		ctx.open("Shop", { tab = "boosts" })
	end

	-- Spalte rechts: Pillen untereinander, rechtsbündig
	local panel = Kit.new("Frame", {
		Name = "Panel",
		AnchorPoint = SETTINGS.anchor,
		Position = SETTINGS.position,
		Size = UDim2.fromOffset(panelWidth(), 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		list = { dir = "V", gap = SETTINGS.gap, ha = "Right" },
	}, root)

	--- Boost-Pillen (Icon-Kreis links ragt 4 px über den Rand: Pille darum 4 px schmaler als die Spalte).
	local rows = {}
	for index = 1, SETTINGS.maxRows do
		local entry = BoostHud.makePill(Kit, Theme, {
			parent = panel,
			name = "Boost" .. index,
			width = panelWidth() - 4,
			height = rowHeight(),
			layoutOrder = index,
			onClick = openShop,
		})
		entry.frame.Visible = false
		rows[index] = entry
	end

	-- Mehr Boosts als Pillen: kleine Marke "+N"; Deckel erreicht: gelbe Marke
	local footer = Kit.new("Frame", {
		Name = "Footer",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = SETTINGS.maxRows + 1,
		list = { dir = "H", gap = 6, ha = "Right", va = "Center" },
	}, panel)
	local moreLabel = Kit.new("TextLabel", {
		Name = "More",
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0.1,
		Text = "",
		TextSize = Theme.textSize.small,
		Font = Theme.font.title,
		TextColor3 = Theme.colors.text,
		LayoutOrder = 1,
		Visible = false,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 1.5 },
		pad = { l = 8, r = 8 },
	}, footer)
	local cappedLabel = Kit.new("TextLabel", {
		Name = "Capped",
		Size = UDim2.fromOffset(0, 22),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.colors.warning,
		BackgroundTransparency = 0,
		Text = "⚠ Deckel erreicht",
		TextSize = Theme.textSize.small,
		Font = Theme.font.title,
		TextColor3 = Theme.colors.textDark,
		LayoutOrder = 2,
		Visible = false,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 1.5 },
		pad = { l = 8, r = 8 },
		textStroke = false,
	}, footer)
	-- Kein Kit.tooltip hier: die Tooltip-Ebene liegt in DinoMenus (DisplayOrder 10) unter dieser Leiste (14).
	-- Die Erklärung (BoostInfo.cappedText) steht im Shop-Reiter "Tränke & Boosts".

	-- Gleiche Skalierung wie die Kit-Menüs (virtuelle Pixel), wie PlaytimeController.
	local function rescale()
		local s = Kit.getScale()
		if type(s) ~= "number" or s <= 0 then
			s = 1
		end
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
		panel.Size = UDim2.fromOffset(panelWidth(), 0)
		for _, row in rows do
			row.setSize(panelWidth() - 4, rowHeight())
		end
	end
	Kit.onViewportChanged(function()
		rescale()
	end)
	rescale()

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

	--- true, wenn die Leiste gerade verdeckt bleiben soll (Kampf, offenes Fenster) – gleiche Regel wie PlaytimeController.
	local function shouldHide(): boolean
		if localPlayer:GetAttribute("InBattle") == true then
			return true
		end
		if not SETTINGS.hideWhenWindowOpen then
			return false
		end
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
		local list = BoostInfo.active()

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
		gui.Enabled = visible
		if not visible then
			return
		end
		for index, row in rows do
			local boost = list[index]
			row.frame.Visible = boost ~= nil
			if boost then
				row.set(boost)
			end
		end
		local more = #list - SETTINGS.maxRows
		moreLabel.Visible = more > 0
		if more > 0 then
			moreLabel.Text = `+{more}`
		end
		cappedLabel.Visible = BoostInfo.capped()
	end

	function handle.destroy()
		alive = false
		gui:Destroy()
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
