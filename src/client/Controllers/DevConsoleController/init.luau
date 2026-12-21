--!nonstrict
-- Access is granted and rechecked by DevConsoleService. UI is built only for authorized players.
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local Net = require(game:GetService("ReplicatedStorage").Shared.Net)
local localPlayer = Players.LocalPlayer
local folder = script.Parent.Parent.UI
local SYSTEM, TOGGLE_KEY = "DevConsole", Enum.KeyCode.M
local WIDTH, HEIGHT, BAR = 964, 548, 62
local UI, C, tools
local gui, window, toggleBar, body, content, status, statusLight, header, subtitle, collapse, modeTag
local getCatalogRemote, doRemote
local catalog, soundBoard, soundPage
local busy, minimized, soundActive = false, false, false
local active, generation, visibilityId = "home", 0, 0
local nav, states = {}, {}
local DevConsoleController = {}
local hex = Color3.fromHex
local center, right = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right

local pages = {
	{ "home", "Übersicht", "menu", "Schnellzugriff", "Fortschritt und Tests" },
	{ "eggs", "Eier öffnen", "eggGolden", "Eier öffnen", "Kostenlos • auch gesperrte Eier" },
	{ "grant", "Dinos geben", "dino", "Dinos geben", "Neue Exemplare für dein Inventar" },
	{ "edit", "Meine Dinos", "inventory", "Dinos bearbeiten", "Nur eigene, verfügbare Exemplare" },
	{ "stats", "Spielerwerte", "upgrade", "Spielerwerte", "Werte direkt im Spielstand ändern" },
	{ "shop", "Shop & Boosts", "shop", "Shop & Boosts", "Kein Robux-Kauf" },
	{ "events", "Events", "meteor", "Godlys & Events", "Animationen und Serverereignisse" },
	{ "sounds", "Sounds", "sound", "Sounds", "Lokale Vorschau" },
	{ "reset", "Zurücksetzen", "trash", "Spielstand zurücksetzen", "Nur dein eigenes Konto" },
}

local function report(message, ok)
	local color = if ok == false then hex("FF90A2") elseif ok then C.green else C.muted
	status.Text, status.TextColor3 = tostring(message), color
	statusLight.BackgroundColor3 = if ok == nil then C.accent else color
end

local function updateAudio()
	if not soundBoard then return end
	local play = active == "sounds" and window.Visible and gui.Enabled and not minimized
	soundPage.Visible = play
	if soundActive == play then return end
	soundActive = play
	if play then soundBoard.activate() else soundBoard.deactivate() end
end

local function preview(id)
	local reveal = require(script.Parent.DrawUIController.Reveal)
	if reveal.godly(id, true) then window.Visible = false end
end

local send, render, refresh
local function go(id)
	active = id
	render()
end

local function renderPage(ctx)
	if active == "eggs" then
		require(folder.ConsoleEggPage).render(ctx)
	elseif active == "grant" or active == "edit" then
		local edit = active == "edit"
		require(folder.ConsoleDinoPage).render(ctx, edit)
	elseif active == "stats" then
		require(folder.ConsoleStatsPage).render(ctx)
	elseif active ~= "sounds" then
		tools[active](ctx)
	end
end

render = function()
	generation += 1
	local stamp = generation
	content:ClearAllChildren()
	content.Visible = active ~= "sounds"
	for id, tab in nav do
		local selected = id == active
		tab.button.BackgroundTransparency = if selected then 0 else 1
		tab.strip.Visible = selected
		tab.text.TextColor3 = if id == "reset" then hex("FF95AC") elseif selected then C.accent else C.muted
		if selected then header.Text, subtitle.Text = tab.title, tab.hint end
	end
	updateAudio()
	if not catalog then
		UI.text(content, "Daten vom Server abrufen …", 0, 102, 732, 50, 18, C.muted, false, center)
		UI.button(content, "Erneut laden", 266, 177, 200, 42, C.raised, function() refresh() end)
		return
	end
	local id = active
	states[id] = states[id] or {}
	local function valid()
		return stamp == generation and window.Visible and gui.Enabled and not minimized
	end
	local ctx = {
		ui = UI, parent = content, catalog = catalog, state = states[id],
		status = report, go = go,
		send = function(...) if valid() then send(...) end end,
		redraw = function() if valid() then render() end end,
		preview = if catalog.hasGodlyPreview then preview else nil,
	}
	local ok, err = pcall(renderPage, ctx)
	if not ok then
		warn("[DevConsole] " .. id .. " " .. tostring(err))
		if stamp == generation then report("Ansicht konnte nicht geladen werden. Bitte aktualisieren.", false) end
	end
end

local function fetch(compact)
	local success, data = pcall(function() return getCatalogRemote:InvokeServer(compact) end)
	if not success or type(data) ~= "table" or not data.ok then
		report(if success and type(data) == "table" and data.message then data.message else "Keine Daten. Bitte aktualisieren.", false)
		return false
	end
	if compact then
		for k, v in data do catalog[k] = v end
	else
		catalog = data
	end
	if catalog.isMockStore and not (catalog.live or catalog.teamTest) then modeTag.Text = "STUDIO    /    TEMPORÄR" end
	return true
end

refresh = function()
	if busy then return end
	if active == "reset" then go("home") end
	busy = true
	report("Aktualisiere …")
	local loaded = fetch(false)
	busy = false
	if loaded then
		report("Bereit    ·    Zum Verschieben die Titelleiste ziehen")
		if window.Visible then render() end
	end
end

-- Do not cover the real hatch with the console. A manual toggle always wins.
local function returnAfterHatch(id)
	local reveal = require(script.Parent.DrawUIController.Reveal)
	local draw = require(script.Parent.DrawUIController)
	local start = os.clock()
	local seen = false
	repeat
		task.wait(0.12)
		if visibilityId ~= id or not gui.Enabled then return end
		local playing = if draw.isRevealBusy then draw.isRevealBusy() else reveal.isVisible()
		if playing then seen = true elseif seen or os.clock() - start > 2 then break end
	until os.clock() - start > 90
	if visibilityId == id and gui.Enabled and not reveal.isVisible() then window.Visible = true end
end

send = function(action, key, amount)
	if busy or localPlayer:GetAttribute("DevConsole") ~= true then return end
	busy = true
	report("Sende …")
	local hatch = action == "openEgg"
	if hatch then window.Visible = false end
	local id = visibilityId
	local ok, result = pcall(function() return doRemote:InvokeServer(action, key, amount) end)
	if not ok or type(result) ~= "table" then
		result = {ok = false, message = "Server nicht erreichbar. Vor dem Wiederholen bitte aktualisieren."}
	end
	report(result.message or "", result.ok)
	if result.ok and action == "giveDino" and result.uid then
		states.edit = {selected = result.uid, search = ""}
	end
	if result.ok and action == "godlyPair" and result.hatches then
		window.Visible = false
		local reveal = require(script.Parent.DrawUIController.Reveal)
		for _, dino in result.hatches do reveal.godly(dino, false) end
	end
	local compact = action == "setStat" or action == "coins" or action == "fossils" or action == "potion"
	if result.ok and action ~= "reset" then fetch(compact) end
	busy = false
	if hatch and id == visibilityId then
		if result.ok then task.spawn(returnAfterHatch, id) else window.Visible = true end
	end
	if window.Visible or hatch then render() end
end

-- Offsets of the top-level frame are screen pixels. Its children share one design scale.
local function installDrag(handle, scale)
	local grabbed, first, origin, topLeft
	local moved = false
	local function place(point)
		local bounds = gui.AbsoluteSize
		local room = bounds - Vector2.new(WIDTH, if minimized then BAR else HEIGHT) * scale.Scale
		topLeft = Vector2.new(math.clamp(point.X, 4, math.max(4, room.X - 4)),
			math.clamp(point.Y, 4, math.max(4, room.Y - 4)))
		window.Position = UDim2.fromOffset(topLeft.X, topLeft.Y)
	end
	local function resize()
		local size = gui.AbsoluteSize
		if size.X < 10 or size.Y < 10 then return end
		scale.Scale = math.min(1.72, math.max(1, size.Y / 770), (size.X - 14) / WIDTH, (size.Y - 14) / HEIGHT)
		local h = if minimized then BAR else HEIGHT
		window.Size = UDim2.fromOffset(WIDTH, h)
		place(if moved and topLeft then topLeft else (size - Vector2.new(WIDTH, HEIGHT) * scale.Scale) / 2)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	window:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if topLeft then place(topLeft) end
	end)
	local function drop() grabbed = nil end
	window:GetPropertyChangedSignal("Visible"):Connect(drop)
	UserInputService.WindowFocusReleased:Connect(drop)
	handle.Active = true
	handle.InputBegan:Connect(function(input)
		if grabbed or (input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch) then return end
		grabbed, first, origin = input, input.Position, topLeft
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not grabbed then return end
		if grabbed.UserInputType == Enum.UserInputType.Touch then
			if input ~= grabbed then return end
		elseif input.UserInputType ~= Enum.UserInputType.MouseMovement then return end
		local d = input.Position - first
		moved = true
		place(origin + Vector2.new(d.X, d.Y))
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == grabbed or (grabbed and grabbed.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseButton1) then drop() end
	end)
	resize()
	return resize
end

local function build()
	UI = require(folder.ConsoleUI)
	C = UI.colors
	tools = require(folder.ConsoleTools)
	local mode = localPlayer:GetAttribute("DevConsoleMode") or "studio"
	local live = mode ~= "studio"
	gui = Instance.new("ScreenGui")
	gui.Name = "DevConsole"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = localPlayer:WaitForChild("PlayerGui")
	window = UI.box(gui, 0, 0, WIDTH, HEIGHT, C.bg, 17, hex("54708D"))
	window.Name, window.Active, window.Visible = "Window", true, false
	local scale = Instance.new("UIScale")
	scale.Parent = window
	local bar = UI.box(window, 0, 0, WIDTH, BAR, hex("1A2739"), 17)
	bar.Name = "Header"
	local handle = UI.box(bar, 0, 0, 712, BAR, C.bg)
	handle.Name, handle.BackgroundTransparency = "Drag", 1
	for i = 0, 5 do UI.box(handle, 17 + i % 2 * 7, 22 + math.floor(i / 2) * 7, 4, 4, hex("829BB8"), 2) end
	UI.text(handle, "Testkonsole", 47, 0, 195, BAR, 24)
	local chip = UI.box(handle, 217, 16, 227, 30, if live then hex("522A3C") else hex("103F43"), 8)
	modeTag = UI.text(chip, if mode == "live" then "LIVE    /    ECHTER SPIELSTAND"
		elseif mode == "teamtest" then "TEAM    /    ECHTER SPIELSTAND" else "STUDIO    /    TESTSPIELSTAND",
		0, 0, 227, 30, 12, if live then hex("FFB0BE") else C.accent, true, center)
	UI.text(handle, "@" .. localPlayer.Name, 459, 0, 235, BAR, 14, C.muted, false, right)
	local resize = installDrag(handle, scale)
	body = UI.box(window, 0, BAR, WIDTH, HEIGHT - BAR, C.bg, 17)
	body.Name = "Body"
	local fill = UI.box(body, 0, -15, WIDTH, 15, bar.BackgroundColor3)
	fill.ZIndex = 0
	UI.box(body, 0, 0, WIDTH, 1, C.line)
	UI.box(body, 190, 1, 1, 469, C.line)

	local boardModule = script:FindFirstChild("SoundBoard")
	if boardModule then
		local ok, board = pcall(require, boardModule)
		if ok then
			soundBoard = board
			soundPage = UI.box(body, 212, 60, 732, 366, C.bg)
			soundPage.Visible = false
			board.mount(soundPage)
		end
	end
	for i, def in pages do
		local id, text, icon = def[1], def[2], def[3]
		if id == "sounds" and not soundBoard then continue end
		local reset = id == "reset"
		local button = UI.button(body, "", 12, if reset then 426 else 14 + (i - 1) * 48, 166, 42,
			if reset then hex("442737") else hex("14383E"), function() go(id) end)
		button.Name = "Tab_" .. id
		button.MouseEnter:Connect(function()
			if active ~= id then button.BackgroundTransparency = 0.42 end
		end)
		button.MouseLeave:Connect(function()
			if active ~= id then button.BackgroundTransparency = 1 end
		end)
		UI.icon(button, icon, 12, 9, 24)
		nav[id] = {
			button = button, title = def[4], hint = def[5],
			text = UI.text(button, text, 46, 0, 120, 42, 14, C.muted),
			strip = UI.box(button, 0, 10, 3, 22, if reset then C.red else C.accent, 2),
		}
	end
	UI.box(body, 18, 409, 154, 1, C.line)
	header = UI.text(body, "", 212, 8, 360, 43, 21)
	subtitle = UI.text(body, "", 572, 9, 372, 43, 14, C.muted, false, right)
	content = UI.box(body, 212, 60, 732, 366, C.bg)
	content.Name = "Page"
	UI.box(body, 212, 441, 732, 1, C.line)
	statusLight = UI.box(body, 214, 459, 8, 8, C.accent, 4)
	status = UI.text(body, "Bereit", 232, 445, 548, 36, 13, C.muted, false)
	status.Name = "Status"
	status.TextWrapped = true
	UI.text(body, "Öffnen / Schließen", 775, 445, 134, 36, 13, C.muted, false, right)
	UI.text(UI.box(body, 916, 451, 28, 24, C.raised, 6, C.line), "M", 0, 0, 28, 24, 13, C.text, true, center)

	local function setSmall(value)
		minimized = value
		body.Visible = not value
		collapse.Text = if value then "+" else "−"
		if value and active == "reset" then go("home") end
		updateAudio()
		resize()
	end
	UI.button(bar, "Aktualisieren", 714, 12, 130, 38, C.raised, refresh, 14).Name = "Refresh"
	collapse = UI.button(bar, "−", 854, 12, 40, 38, C.raised, function() setSmall(not minimized) end, 22)
	collapse.Name = "Collapse"
	UI.button(bar, "×", 904, 12, 42, 38, hex("74354C"), function() window.Visible = false end, 25).Name = "Close"
	window:GetPropertyChangedSignal("Visible"):Connect(function()
		if window.Visible then resize() end
		visibilityId += 1
		gui.DisplayOrder = if window.Visible then 60 else 12
		if not window.Visible then
			if active == "reset" then go("home") end
			if minimized then setSmall(false) end
		end
		updateAudio()
	end)
	local toggle = Instance.new("TextButton")
	toggle.Name = "Toggle"
	require(folder.StudioTools)(toggle, window, "Console")
	toggleBar = toggle.Parent
	if mode == "live" then
		toggle.Text = "Cheats"
		toggle.Size = UDim2.fromOffset(64, 30)
	end
	toggle.Activated:Connect(DevConsoleController.toggle)
	render()
end

function DevConsoleController.toggle()
	if not window or localPlayer:GetAttribute("DevConsole") ~= true then return end
	window.Visible = not window.Visible
	if window.Visible then refresh() end
end

local function isConsoleKey(input: InputObject): boolean
	return input.KeyCode == TOGGLE_KEY
		and not input:IsModifierKeyDown(Enum.ModifierKey.Shift)
		and not input:IsModifierKeyDown(Enum.ModifierKey.Ctrl)
		and not input:IsModifierKeyDown(Enum.ModifierKey.Alt)
		and not input:IsModifierKeyDown(Enum.ModifierKey.Meta)
end

local started = false

function DevConsoleController:Start()
	if started then return end
	started = true
	local mounting = false

	-- Spieler ohne Freigabe warten weder auf Remotes noch auf eine Taste.
	local function syncAccess()
		local allowed = localPlayer:GetAttribute("DevConsole") == true
		if not allowed and window then window.Visible = false end
		if gui then gui.Enabled = allowed end
		if toggleBar then toggleBar.Enabled = allowed end
		if not allowed or gui or mounting then return end
		mounting = true
		local okCatalog, catalogRemote = pcall(Net.func, SYSTEM, "GetCatalog")
		local okDo, actionRemote = pcall(Net.func, SYSTEM, "Do")
		if not okCatalog or not okDo or catalogRemote == nil or actionRemote == nil then
			mounting = false
			warn("[DevConsole] Remotes fehlen (DevConsoleService).")
			return
		end
		if localPlayer:GetAttribute("DevConsole") ~= true then
			mounting = false
			return
		end
		getCatalogRemote = catalogRemote
		doRemote = actionRemote
		build()
		mounting = false
		if localPlayer:GetAttribute("DevConsole") ~= true then syncAccess() end
		local heldKey: Enum.KeyCode? = nil
		UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if processed or heldKey or input.UserInputType ~= Enum.UserInputType.Keyboard then
				return
			end
			if not UserInputService:GetFocusedTextBox() and isConsoleKey(input) then
				heldKey = input.KeyCode
				DevConsoleController.toggle()
			end
		end)
		UserInputService.InputEnded:Connect(function(input: InputObject)
			if input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == heldKey then
				heldKey = nil
			end
		end)
		UserInputService.WindowFocusReleased:Connect(function()
			heldKey = nil
		end)
	end

	localPlayer:GetAttributeChangedSignal("DevConsole"):Connect(syncAccess)
	task.spawn(syncAccess)
end

return DevConsoleController
