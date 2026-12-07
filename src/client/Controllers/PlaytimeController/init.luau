--!strict
--[[
	PlaytimeController – Leiste "Spielzeit-Belohnungen" (fast-paced 07.12.2026). Doku: docs/systeme/PlaytimeRewards.md.

	Der Client zeigt nur an. Zählen, Tageswechsel, Abhol-Fach und Vergeben macht PlaytimeService auf dem Server.

	- Kleine Leiste am linken Bildschirmrand (eigenes ScreenGui "PlaytimeRewards", DisplayOrder 13 im Menü-Band
	  10–19): nächste Belohnung (`label`) mit Countdown, Fortschritt des Tages, "Pausiert" bei AFK, Knopf
	  "Abholen", sobald etwas bereit ist (auch für das Abhol-Fach). Kit-UI (UI/Kit, UI/Theme).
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

type Ui = {
	gui: ScreenGui,
	root: Frame,
	scale: UIScale,
	panel: Frame,
	title: TextLabel,
	nextLabel: TextLabel,
	timeLabel: TextLabel,
	progress: any,
	mailboxLabel: TextLabel,
	claimButton: TextButton,
}

local ui: Ui? = nil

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

local function panelWidth(): number
	if Kit.isCompact() then
		return tonumber(uiConfig.widthCompact) or 200
	end
	return tonumber(uiConfig.width) or 236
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
		return
	end

	local elapsed = os.clock() - receivedAt
	local seconds = (tonumber(s.seconds) or 0) + (if s.counting == true then elapsed else 0)
	local colors = Theme.colors

	if s.enabled ~= true then
		view.nextLabel.Text = t("disabled")
		view.timeLabel.Text = ""
	elseif type(s.nextMinutes) == "number" then
		view.nextLabel.Text = t("next", { label = s.nextLabel or "" })
		local remaining = s.nextMinutes * 60 - seconds
		if s.afk == true then
			view.timeLabel.Text = t("paused")
			view.timeLabel.TextColor3 = colors.warning
		elseif remaining <= 0 then
			view.timeLabel.Text = t("nextReady")
			view.timeLabel.TextColor3 = colors.success
		else
			view.timeLabel.Text = t("nextIn", { time = Kit.fmt.duration(remaining) })
			view.timeLabel.TextColor3 = colors.textDim
		end
	else
		view.nextLabel.Text = t("allDone")
		local dayLeft = math.max((tonumber(s.dayEndsIn) or 0) - elapsed, 0)
		view.timeLabel.Text = t("newDayIn", { time = Kit.fmt.duration(dayLeft) })
		view.timeLabel.TextColor3 = colors.textDim
	end

	-- Fortschritt des Tages: Sekunden bis zur letzten Belohnung, Text "verdient / alle"
	local rewards = if type(s.rewards) == "table" then s.rewards else {}
	local last = rewards[#rewards]
	local lastSeconds = if type(last) == "table" and type(last.minutes) == "number" then last.minutes * 60 else 0
	local fraction = if lastSeconds > 0 then math.clamp(seconds / lastSeconds, 0, 1) else 0
	local done = (tonumber(s.claimedCount) or 0) + (tonumber(s.readyCount) or 0)
	view.progress.set(fraction, t("progress", { done = done, total = tonumber(s.total) or #rewards }))
	view.progress.setColor(if s.afk == true then colors.warning elseif fraction >= 1 then colors.success else colors.accent)

	view.mailboxLabel.Visible = mailboxCount > 0
	view.mailboxLabel.Text = t("mailbox", { count = mailboxCount })

	local count = (tonumber(s.readyCount) or 0) + mailboxCount
	view.claimButton.Visible = count > 0
	if not claiming then
		Kit.setButton(view.claimButton, { text = t("claimCount", { count = count }), enabled = true })
	end
end

local function toastAll(list: any, kind: string)
	if type(list) ~= "table" then
		return
	end
	for _, message in list do
		if type(message) == "string" and message ~= "" then
			Kit.toast(message, kind, 5)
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

	-- STUDIO-TEST: Lage links etwas über der Mitte (PlaytimeRewards.ui.position) auf PC und Handy prüfen:
	-- frei von Chat (oben links), Daumen-Stick (unten links), Auto-Open-Anzeige (unten links) und HUD.
	local panel: Frame = Kit.new("Frame", {
		Name = "Bar",
		AnchorPoint = if typeof(uiConfig.anchor) == "Vector2" then uiConfig.anchor else Vector2.new(0, 0.5),
		Position = if typeof(uiConfig.position) == "UDim2" then uiConfig.position else UDim2.new(0, 12, 0.45, 0),
		Size = UDim2.fromOffset(panelWidth(), 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Theme.colors.panel, -- Fortschrittsbalken ist panelDark und hebt sich so ab
		BackgroundTransparency = 0.08,
		corner = Theme.corner.m,
		stroke = { color = Theme.colors.stroke, thickness = 1.5 },
		pad = { l = 10, r = 10, t = 8, b = 10 },
		list = { dir = "V", gap = 5 },
	}, root)

	local title = Kit.label({
		parent = panel,
		name = "Title",
		text = t("title"),
		textSize = Theme.textSize.tiny + 1,
		color = Theme.colors.textDim,
		bold = true,
		wrap = false,
		truncate = true,
		layoutOrder = 1,
	})
	local nextLabel = Kit.label({
		parent = panel,
		name = "Next",
		text = "",
		textSize = Theme.textSize.body - 1,
		bold = true,
		wrap = false,
		truncate = true,
		layoutOrder = 2,
	})
	local timeLabel = Kit.label({
		parent = panel,
		name = "Time",
		text = "",
		textSize = Theme.textSize.small,
		color = Theme.colors.textDim,
		wrap = false,
		truncate = true,
		layoutOrder = 3,
	})
	local progress = Kit.progress({
		parent = panel,
		height = 16,
		value = 0,
		color = Theme.colors.accent,
		text = "",
		layoutOrder = 4,
	})
	local mailboxLabel = Kit.label({
		parent = panel,
		name = "Mailbox",
		text = "",
		textSize = Theme.textSize.small,
		color = Theme.colors.currency,
		wrap = false,
		truncate = true,
		layoutOrder = 5,
	})
	mailboxLabel.Visible = false
	local claimButton = Kit.button({
		parent = panel,
		name = "Claim",
		text = t("claim"),
		style = "success",
		size = UDim2.new(1, 0, 0, Theme.sizes.buttonHeightSmall),
		layoutOrder = 6,
		onClick = function()
			PlaytimeController.claim()
		end,
	})
	claimButton.Visible = false

	local view: Ui = {
		gui = gui,
		root = root,
		scale = scale,
		panel = panel,
		title = title,
		nextLabel = nextLabel,
		timeLabel = timeLabel,
		progress = progress,
		mailboxLabel = mailboxLabel,
		claimButton = claimButton,
	}

	-- Gleiche Skalierung wie die Kit-Menüs (virtuelle Pixel).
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
