--!nonstrict
--[[
	MenuController/BoostHud.luau – kleine Leiste "aktive Boosts" mit Restzeit (Shop-Ausbau 08.12.2026).

	Eigenes ScreenGui "ActiveBoosts", DisplayOrder Config/Monetization `ui.boostHudDisplayOrder` (14, Menü-Band 10–19,
	docs/SCHNITTSTELLEN.md). Liste aus der Glück-Aufschlüsselung des Servers (`activeBoosts`, State "luck" =
	Draw.LuckUpdate / Draw.GetLuck) über BoostInfo.luau; Server-Glück gilt für alle und steht dort auch drin.
	Countdown läuft lokal (Server-Zeit, Util.secondsUntil).

	- Rechts am Rand, etwa auf Höhe der Spielzeit-Leiste links (PlaytimeController, DisplayOrder 13), damit sich die
	  beiden nicht stören. Ausgeblendet, wenn nichts läuft, im Kampf (Spieler-Attribut "InBattle") und solange ein
	  Menü-Fenster, das Zieh-Fenster oder die Kampf-Lobby offen ist (wie die Spielzeit-Leiste).
	- Tippen öffnet den Shop-Reiter "Tränke & Boosts".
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
	--- Lage: rechter Rand, leicht über der Mitte (Spielzeit-Leiste liegt links bei 0.45).
	-- STUDIO-TEST: auf PC und Handy prüfen: frei von Spielerliste (oben rechts), Sprung-Knopf (unten rechts) und HUD.
	anchor = Vector2.new(1, 0.5),
	position = UDim2.new(1, -12, 0.45, 0),
	width = 210,
	widthCompact = 172,
	--- So viele Boosts als Zeile, der Rest als "+N weitere".
	maxRows = 5,
	--- Aktualisierung des Countdowns (Sekunden).
	refreshSeconds = 0.5,
	--- Wie die Spielzeit-Leiste: ausblenden, solange ein Fenster offen ist.
	hideWhenWindowOpen = true,
	--- Ersatz-DisplayOrder, falls Config/Monetization.ui fehlt.
	displayOrder = 14,
	title = "Aktive Boosts",
}

local BoostHud = {}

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

	-- Die Leiste ist selbst ein Knopf: Tippen öffnet den Shop (Reiter "Tränke & Boosts").
	local panel = Kit.new("TextButton", {
		Name = "Panel",
		Text = "",
		AutoButtonColor = false,
		onClick = function()
			ctx.open("Shop", { tab = "boosts" })
		end,
		AnchorPoint = SETTINGS.anchor,
		Position = SETTINGS.position,
		Size = UDim2.fromOffset(panelWidth(), 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.colors.panel,
		BackgroundTransparency = 0.12,
		corner = Theme.corner.m,
		stroke = { color = Theme.colors.luck, thickness = 1.5, transparency = 0.3 },
		pad = { l = 10, r = 10, t = 6, b = 8 },
		list = { dir = "V", gap = 3 },
	}, root)

	Kit.label({
		parent = panel,
		name = "Title",
		text = SETTINGS.title,
		textSize = Theme.textSize.tiny + 1,
		color = Theme.colors.textDim,
		bold = true,
		wrap = false,
		truncate = true,
		layoutOrder = 0,
	})

	local rows = {}
	for index = 1, SETTINGS.maxRows do
		local row = Kit.new("Frame", {
			Name = "Boost" .. index,
			Size = UDim2.new(1, 0, 0, 20),
			LayoutOrder = index,
			Visible = false,
		}, panel)
		local name = Kit.new("TextLabel", {
			Name = "Name",
			Size = UDim2.new(1, -52, 1, 0),
			Text = "",
			TextSize = Theme.textSize.small,
			Font = Theme.font.bold,
			TextColor3 = Theme.colors.luck,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
		local time = Kit.new("TextLabel", {
			Name = "Time",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(0, 50, 1, 0),
			Text = "",
			TextSize = Theme.textSize.small,
			TextColor3 = Theme.colors.text,
			TextXAlignment = Enum.TextXAlignment.Right,
		}, row)
		rows[index] = { frame = row, name = name, time = time }
	end
	local moreLabel = Kit.label({
		parent = panel,
		name = "More",
		text = "",
		textSize = Theme.textSize.tiny + 1,
		color = Theme.colors.textDim,
		wrap = false,
		layoutOrder = SETTINGS.maxRows + 1,
	})
	moreLabel.Visible = false
	local cappedLabel = Kit.label({
		parent = panel,
		name = "Capped",
		text = "Boost-Deckel erreicht",
		textSize = Theme.textSize.tiny + 1,
		color = Theme.colors.warning,
		wrap = false,
		truncate = true,
		layoutOrder = SETTINGS.maxRows + 2,
	})
	cappedLabel.Visible = false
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
				row.name.Text = `{boost.label} {boost.multiplierText}`
				row.time.Text = Kit.fmt.duration(boost.remaining)
			end
		end
		local more = #list - SETTINGS.maxRows
		moreLabel.Visible = more > 0
		if more > 0 then
			moreLabel.Text = `+{more} weitere`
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
