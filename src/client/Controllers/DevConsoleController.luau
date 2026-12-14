--!strict
--[[
	DevConsoleController – Test-Konsole für Spieltester, NUR in Roblox Studio und im Team-Test (13.12.2026, Wunsch des
	Nutzers). Server: src/server/Services/DevConsoleService.luau. Der Knopf erscheint nur, wenn der Server das
	Spieler-Attribut "DevConsole" setzt (Studio: alle; Team-Test: Besitzer und Test-Konten; live: nie).

	Knopf "TEST" links am Rand oder Taste F2 öffnet das Fenster:
	    Münzen und Fossilien   feste Beträge (+/-) und eigenes Feld
	    Gamepässe              an/aus (z. B. Triple Open, Auto Open, Glück-Pässe), grün = aktiv
	    Glückstränke           +15 / +60 Min. je Stufe
	    Produkte               alles aus dem Shop geben wie gekauft (Tränke, Boosts, Pakete, ...)
	    Spielstand             komplett zurücksetzen (zweimal klicken), danach Test neu starten
	Absichtlich einfache Teile ohne UI/Kit-Fenster: ein Werkzeug für Tests, nicht Teil des Spiels.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Net = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Net") :: ModuleScript) :: any

local localPlayer = Players.LocalPlayer

local SYSTEM = "DevConsole"
local TOGGLE_KEY = Enum.KeyCode.F2

local COLOR_BG = Color3.fromRGB(24, 26, 34)
local COLOR_PANEL = Color3.fromRGB(36, 40, 52)
local COLOR_BUTTON = Color3.fromRGB(58, 79, 224)
local COLOR_MINUS = Color3.fromRGB(150, 60, 60)
local COLOR_ON = Color3.fromRGB(62, 158, 37)
local COLOR_OFF = Color3.fromRGB(80, 84, 98)
local COLOR_TEXT = Color3.fromRGB(240, 240, 245)
local COLOR_DIM = Color3.fromRGB(170, 175, 190)
local FONT = Enum.Font.GothamBold

local DevConsoleController = {}

local gui: ScreenGui? = nil
local window: Frame? = nil
local list: ScrollingFrame? = nil
local statusLabel: TextLabel? = nil
local busy = false

local getCatalogRemote: RemoteFunction? = nil
local doRemote: RemoteFunction? = nil

local refreshCatalog: () -> ()

---------------------------------------------------------------------------
-- Bausteine
---------------------------------------------------------------------------

local function corner(parent: Instance, radius: number?)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 6)
	c.Parent = parent
end

local function label(parent: Instance, text: string, size: number, color: Color3?, height: number?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.new(1, 0, 0, height or (size + 8))
	l.Font = FONT
	l.TextSize = size
	l.TextColor3 = color or COLOR_TEXT
	l.TextXAlignment = Enum.TextXAlignment.Left
	l.TextWrapped = true
	l.Text = text
	l.Parent = parent
	return l
end

local function button(parent: Instance, text: string, color: Color3, width: number?, onClick: () -> ()): TextButton
	local b = Instance.new("TextButton")
	b.AutoButtonColor = true
	b.BackgroundColor3 = color
	b.Size = UDim2.new(0, width or 96, 0, 30)
	b.Font = FONT
	b.TextSize = 14
	b.TextColor3 = COLOR_TEXT
	b.TextWrapped = true
	b.Text = text
	corner(b)
	b.Parent = parent
	b.Activated:Connect(onClick)
	return b
end

local function row(parent: Instance, height: number?): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, height or 30)
	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.Padding = UDim.new(0, 6)
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = f
	f.Parent = parent
	return f
end

local function wrapRow(parent: Instance): Frame
	local f = Instance.new("Frame")
	f.BackgroundTransparency = 1
	f.Size = UDim2.new(1, 0, 0, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(0, 168, 0, 34)
	layout.CellPadding = UDim2.new(0, 6, 0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = f
	f.Parent = parent
	return f
end

local function setStatus(text: string, ok: boolean)
	local l = statusLabel
	if l then
		l.Text = text
		l.TextColor3 = if ok then Color3.fromRGB(155, 225, 90) else Color3.fromRGB(255, 130, 115)
	end
end

local function shortNumber(n: number): string
	local abs = math.abs(n)
	if abs >= 1e12 then
		return string.format("%.1fT", n / 1e12)
	elseif abs >= 1e9 then
		return string.format("%.1fB", n / 1e9)
	elseif abs >= 1e6 then
		return string.format("%.1fM", n / 1e6)
	elseif abs >= 1e3 then
		return string.format("%.1fK", n / 1e3)
	end
	return tostring(math.floor(n))
end

---------------------------------------------------------------------------
-- Server
---------------------------------------------------------------------------

local function send(action: string, key: any, amount: any)
	if busy then
		return
	end
	local remote = doRemote
	if remote == nil then
		setStatus("Konsole nicht verbunden (nur in Studio).", false)
		return
	end
	busy = true
	task.spawn(function()
		local ok, result = pcall(function()
			return remote:InvokeServer(action, key, amount)
		end)
		busy = false
		if ok and type(result) == "table" then
			setStatus(tostring(result.message or ""), result.ok == true)
		else
			setStatus("Fehler: " .. tostring(result), false)
		end
		refreshCatalog()
	end)
end

---------------------------------------------------------------------------
-- Fenster
---------------------------------------------------------------------------

local function section(title: string)
	local parent = list
	if parent then
		label(parent, title, 16, Color3.fromRGB(255, 210, 74), 26)
	end
end

local function amountSection(title: string, action: string, steps: { number }, current: number)
	local parent = list
	if parent == nil then
		return
	end
	section(`{title}  (jetzt: {shortNumber(current)})`)
	local plus = row(parent)
	for _, step in steps do
		button(plus, "+" .. shortNumber(step), COLOR_BUTTON, 80, function()
			send(action, nil, step)
		end)
	end
	local custom = row(parent)
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(0, 170, 0, 30)
	box.BackgroundColor3 = COLOR_PANEL
	box.TextColor3 = COLOR_TEXT
	box.PlaceholderText = "Betrag, z. B. 2500000"
	box.PlaceholderColor3 = COLOR_DIM
	box.Font = FONT
	box.TextSize = 14
	box.Text = ""
	box.ClearTextOnFocus = false
	corner(box)
	box.Parent = custom
	button(custom, "Geben", COLOR_ON, 80, function()
		local n = tonumber((string.gsub(box.Text, "[^%d%-]", "")))
		if n then
			send(action, nil, n)
		else
			setStatus("Bitte eine Zahl eingeben.", false)
		end
	end)
	button(custom, "Abziehen", COLOR_MINUS, 80, function()
		local n = tonumber((string.gsub(box.Text, "[^%d]", "")))
		if n then
			send(action, nil, -n)
		else
			setStatus("Bitte eine Zahl eingeben.", false)
		end
	end)
end

local function render(catalog: any)
	local parent = list
	if parent == nil then
		return
	end
	for _, child in parent:GetChildren() do
		if not child:IsA("UIListLayout") and not child:IsA("UIPadding") then
			child:Destroy()
		end
	end

	amountSection("Münzen", "coins", { 1000, 100000, 10000000, 1000000000 }, tonumber(catalog.coins) or 0)
	amountSection("Fossilien", "fossils", { 100, 10000, 1000000 }, tonumber(catalog.fossils) or 0)

	section("Gamepässe (an/aus, gilt bis zum Verlassen)")
	local passGrid = wrapRow(parent)
	for _, pass in catalog.passes or {} do
		local owned = pass.owned == true
		local b = button(passGrid, (if owned then "✓ " else "") .. pass.name, if owned then COLOR_ON else COLOR_OFF, nil, function()
			send(if owned then "passOff" else "pass", pass.key)
		end)
		b.Name = pass.key
	end

	section("Glückstränke")
	for _, potion in catalog.potions or {} do
		local r = row(parent)
		local left = tonumber(potion.secondsLeft) or 0
		local info = label(r, `×{potion.multiplier}  ({if left > 0 then math.ceil(left / 60) .. " Min. aktiv" else "aus"})`, 14, COLOR_DIM, 30)
		info.Size = UDim2.new(0, 150, 0, 30)
		button(r, "+15 Min.", COLOR_BUTTON, 80, function()
			send("potion", potion.id, 15)
		end)
		button(r, "+60 Min.", COLOR_BUTTON, 80, function()
			send("potion", potion.id, 60)
		end)
	end

	section("Spielstand")
	local resetRow = row(parent)
	local armedUntil = 0
	local resetButton: TextButton
	resetButton = button(resetRow, "Spielstand zurücksetzen", COLOR_MINUS, 230, function()
		local now = os.clock()
		if now > armedUntil then
			armedUntil = now + 4
			resetButton.Text = "Wirklich? Nochmal klicken"
			task.delay(4, function()
				if resetButton.Parent ~= nil and os.clock() >= armedUntil then
					resetButton.Text = "Spielstand zurücksetzen"
				end
			end)
			return
		end
		armedUntil = 0
		send("reset")
	end)
	local resetInfo = label(resetRow, "Alles weg wie bei einem neuen Spieler. Danach wirst du entfernt: Test neu starten.", 12, COLOR_DIM, 30)
	resetInfo.Size = UDim2.new(1, -240, 0, 30)

	section("Shop-Produkte (geben wie gekauft)")
	local productGrid = wrapRow(parent)
	for _, product in catalog.products or {} do
		local b = button(productGrid, product.name, COLOR_PANEL, nil, function()
			send("product", product.key)
		end)
		b.Name = product.key
	end
end

function refreshCatalog()
	local remote = getCatalogRemote
	local w = window
	if remote == nil or w == nil or not w.Visible then
		return
	end
	task.spawn(function()
		local ok, result = pcall(function()
			return remote:InvokeServer()
		end)
		if ok and type(result) == "table" and result.ok == true then
			render(result)
		end
	end)
end

local function build()
	local playerGui = localPlayer:WaitForChild("PlayerGui")
	local screen = Instance.new("ScreenGui")
	screen.Name = "DevConsole"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 12
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Parent = playerGui
	gui = screen

	local frame = Instance.new("Frame")
	frame.Name = "Window"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.new(0, 560, 0.8, 0)
	frame.BackgroundColor3 = COLOR_BG
	frame.Visible = false
	frame.Active = true
	corner(frame, 10)
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(255, 197, 49)
	stroke.Thickness = 2
	stroke.Parent = frame
	frame.Parent = screen
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		screen.DisplayOrder = if frame.Visible then 60 else 12
	end)
	window = frame

	local title = label(frame, "TEST-KONSOLE (nur Studio und Team-Test)", 18, Color3.fromRGB(255, 197, 49), 30)
	title.Position = UDim2.fromOffset(14, 8)
	title.Size = UDim2.new(1, -70, 0, 30)
	local close = button(frame, "X", COLOR_MINUS, 36, function()
		frame.Visible = false
	end)
	close.Position = UDim2.new(1, -46, 0, 8)

	local status = label(frame, "F2 öffnet und schliesst die Konsole.", 14, COLOR_DIM, 20)
	status.Position = UDim2.fromOffset(14, 38)
	status.Size = UDim2.new(1, -28, 0, 20)
	statusLabel = status

	local scroll = Instance.new("ScrollingFrame")
	scroll.Position = UDim2.fromOffset(10, 64)
	scroll.Size = UDim2.new(1, -20, 1, -74)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.CanvasSize = UDim2.new()
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll
	local pad = Instance.new("UIPadding")
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = scroll
	scroll.Parent = frame
	list = scroll

	local toggle = Instance.new("TextButton")
	toggle.Name = "Toggle"
	toggle.AnchorPoint = Vector2.new(0, 0.5)
	toggle.Position = UDim2.new(0, 6, 0.72, 0)
	toggle.Size = UDim2.fromOffset(54, 30)
	toggle.BackgroundColor3 = Color3.fromRGB(255, 148, 14)
	toggle.Font = FONT
	toggle.TextSize = 14
	toggle.TextColor3 = COLOR_TEXT
	toggle.Text = "TEST"
	corner(toggle)
	toggle.Parent = screen
	toggle.Activated:Connect(function()
		DevConsoleController.toggle()
	end)
end

function DevConsoleController.toggle()
	local w = window
	if w == nil then
		return
	end
	w.Visible = not w.Visible
	if w.Visible then
		refreshCatalog()
	end
end

function DevConsoleController:Start()
	-- Nur in Studio-Clients (Play und Team-Test). Freigeben tut der Server mit dem Attribut "DevConsole".
	if not RunService:IsStudio() then
		return
	end
	task.spawn(function()
		while localPlayer:GetAttribute("DevConsole") ~= true do
			localPlayer:GetAttributeChangedSignal("DevConsole"):Wait()
		end
		local okCatalog, catalogRemote = pcall(Net.func, SYSTEM, "GetCatalog")
		local okDo, actionRemote = pcall(Net.func, SYSTEM, "Do")
		if not okCatalog or not okDo or catalogRemote == nil or actionRemote == nil then
			warn("[DevConsole] Remotes fehlen (DevConsoleService).")
			return
		end
		getCatalogRemote = catalogRemote
		doRemote = actionRemote
		build()
		UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
			if not processed and input.KeyCode == TOGGLE_KEY then
				DevConsoleController.toggle()
			end
		end)
	end)
end

return DevConsoleController
