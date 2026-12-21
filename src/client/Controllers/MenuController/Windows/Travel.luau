--!nonstrict
--[[
	Windows/Travel.luau – Reise-Menü (21.12.2026, Wunsch des Nutzers): oben die vier Zeitalter, darunter die vier
	Drachenwelten und die vier Unterwasserwelten (am Handy scrollt die Liste). Gesperrte Ziele zeigen ein Schloss und was fehlt. Ein Klick auf ein offenes Ziel schliesst das Fenster,
	dann baut sich auf dem Sockel das Portal oder die Zeitmaschine auf (TimeMachineController).

	Öffnen: ctx.open("Travel") (Zone "Travel", Schild neben dem Sockel). Werte: Shared/Config/Travel.
	Server: TravelMenuService (Travel.GetState, Travel.Choose).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Travel = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Travel") :: ModuleScript) :: any

return function(ctx)
	local UI = require(script.Parent.Parent.Parent.Parent.UIStyle.Kit)
	local C = UI.Theme.colors
	local Remotes = ctx.Remotes
	local TEXT = Travel.text
	local WHITE, INK = Color3.new(1, 1, 1), Color3.fromHex("#0C0C18")

	-- Unterwasserwelt nur, wenn es sie hier gibt (Config/SeaRelease: im Moment nur in Studio)
	local KINDS = { "age", "sky" }
	for _, place in Travel.places do
		if place.kind == "sea" then
			table.insert(KINDS, "sea")
			break
		end
	end

	local win = UI.panel({
		title = TEXT.title, icon = "special", name = "Travel", family = "purple", size = Vector2.new(900, if #KINDS > 2 then 690 else 560),
	})
	local handle = {}
	local cards = {}
	local state = nil
	local busy = false
	local pictured = false

	local function scaled(opts, parent, max)
		opts.TextScaled = true
		opts.TextWrapped = true
		local label = UI.text(opts, parent)
		UI.new("UITextSizeConstraint", { MaxTextSize = max, MinTextSize = 8 }, label)
		return label
	end

	--- Bild des Ziels: das Tor selbst (Vorlage des Servers), einmal gezeichnet und ohne Bewegung.
	local function picture(card)
		local store = ReplicatedStorage:FindFirstChild(Travel.templates)
		local template = if store then store:FindFirstChild(card.place.id) else nil
		if template == nil then
			return false
		end
		local model = template:Clone()
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				if d.Transparency >= 0.98 then
					d:Destroy()
				end
			elseif not d:IsA("Model") and not d:IsA("SurfaceAppearance") and not d:IsA("DataModelMesh") and not d:IsA("Decal") then
				d:Destroy()
			end
		end
		model:PivotTo(CFrame.identity)
		model.Parent = card.view
		return true
	end

	local function shake(card)
		card.button.Rotation = 0
		task.spawn(function()
			for _, angle in { 3, -3, 2, -2, 0 } do
				TweenService:Create(card.button, TweenInfo.new(0.05), { Rotation = angle }):Play()
				task.wait(0.05)
			end
		end)
	end

	local function notify(text)
		if type(text) == "string" and text ~= "" then
			ctx.callController("LobbyController", "notify", text)
		end
	end

	local function press(card)
		local info = if state then state.places[card.place.id] else nil
		if busy or info == nil then
			return
		end
		if not info.open or state.here == card.place.id then
			shake(card)
			if not info.open then
				ctx.callController("SoundController", "play", "portalLocked")
			end
			return
		end
		busy = true
		UI.sound("click")
		local called, ok, message = Remotes.invoke("Travel", "Choose", card.place.id)
		busy = false
		if called and ok then
			win.close()
		elseif called then
			shake(card)
		end
		notify(message)
	end

	local function build(place, index, row)
		local button = UI.new("TextButton", {
			Name = place.id, Position = UDim2.new((index - 1) / 4, 5, 0, 0), Size = UDim2.new(0.25, -10, 1, 0),
			BackgroundColor3 = WHITE, corner = 14, stroke = { color = C.outline, thickness = 3 },
			gradient = { top = place.top, bottom = place.bottom }, textStroke = false, ZIndex = 2,
		}, row)
		button:SetAttribute("AutoClickSound", false)
		UI.studs(button, 210, 200, 0.86, 2, 14)
		UI.new("UIStroke", {
			BorderStrokePosition = Enum.BorderStrokePosition.Inner, Color = WHITE, Thickness = 2, Transparency = 0.55,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}, button)
		local view = UI.new("ViewportFrame", {
			Name = "Bild", Position = UDim2.fromScale(0.02, 0.03), Size = UDim2.fromScale(0.96, 0.75), ZIndex = 3,
			Ambient = Color3.fromRGB(175, 175, 190), LightColor = Color3.fromRGB(255, 250, 240),
			LightDirection = Vector3.new(0.4, -0.7, 0.9), corner = 12,
		}, button)
		local camera = Instance.new("Camera")
		camera.FieldOfView = 30
		camera.CFrame = CFrame.lookAt(Vector3.new(9, 17, -66), Vector3.new(0, 16.5, 0))
		if place.kind == "sea" then
			camera.CFrame = CFrame.lookAt(Vector3.new(11, 20, -84), Vector3.new(0, 19.5, 0)) -- das Kraken-Portal ist höher
		end
		camera.Parent = view
		view.CurrentCamera = camera

		local bar = UI.new("Frame", {
			Name = "Leiste", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -5), Size = UDim2.new(1, -10, 0.24, 0),
			BackgroundColor3 = INK, BackgroundTransparency = 0.42, corner = 10, ZIndex = 5,
		}, button)
		scaled({
			text = place.name, font = "title", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -10, 0.86, 0), ZIndex = 6, textStroke = 2,
		}, bar, 23)

		local chip = UI.new("Frame", {
			Name = "Status", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 7), Size = UDim2.new(0.74, 0, 0.16, 0),
			BackgroundColor3 = WHITE, corner = 9, stroke = { color = C.outline, thickness = 2 }, ZIndex = 7, Visible = false,
			gradient = UI.Theme.families.green,
		}, button)
		local chipText = scaled({
			text = TEXT.here, Position = UDim2.fromScale(0.05, 0.1), Size = UDim2.fromScale(0.9, 0.8), ZIndex = 8, textStroke = 1.5,
		}, chip, 17)

		local cover = UI.new("Frame", {
			Name = "Gesperrt", Position = UDim2.fromScale(0, 0), Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK,
			BackgroundTransparency = 0.42, corner = 14, ZIndex = 4, Visible = false,
		}, button)
		UI.icon("lock", 60, cover, {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.06), Size = UDim2.fromScale(0.4, 0.4), ZIndex = 5,
		})
		local reason = scaled({
			text = "", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.47), Size = UDim2.new(0.92, 0, 0.27, 0),
			ZIndex = 5, textStroke = 2, color = Color3.fromHex("#FFE27A"),
		}, cover, 19)

		local card = { place = place, button = button, view = view, chip = chip, chipText = chipText, cover = cover, reason = reason }
		UI.fx.interactive(button, button, UI.fx.sweep(button, 14, 6))
		button.Activated:Connect(function()
			press(card)
		end)
		table.insert(cards, card)
	end

	local TITLES = { age = TEXT.eras, sky = TEXT.worlds, sea = TEXT.seas }
	local GAP, SMALLEST = 6, 138
	local list = UI.scrollList({ name = "Welten", parent = win.body, gap = GAP, pad = { l = 0, r = 0, t = 0, b = 2 } })
	local holders = {}
	--- Alle drei Reihen füllen das Fenster; ist es zu niedrig (Handy), behalten sie ihre Höhe und die Liste scrollt.
	local function fitRows()
		local size = win.body.Size.Y
		local height = win.size().Y * size.Scale + size.Offset - 2
		local each = math.max(SMALLEST, math.floor((height - GAP * (#KINDS - 1)) / #KINDS))
		for _, holder in holders do
			holder.Size = UDim2.new(1, 0, 0, each)
		end
	end
	for section, kind in KINDS do
		local holder = UI.new("Frame", { Name = kind, LayoutOrder = section, Size = UDim2.new(1, 0, 0, SMALLEST) }, list)
		table.insert(holders, holder)
		scaled({
			text = TITLES[kind], font = "title", align = "Left",
			Position = UDim2.new(0, 10, 0, 0), Size = UDim2.new(1, -20, 0.14, 0), textStroke = 2.4,
		}, holder, 26)
		local row = UI.new("Frame", { Name = "Karten", Position = UDim2.fromScale(0, 0.17), Size = UDim2.fromScale(1, 0.81) }, holder)
		local index = 0
		for _, place in Travel.places do
			if place.kind == kind then
				index += 1
				build(place, index, row)
			end
		end
	end

	fitRows()
	win.onResize(fitRows)

	local function render()
		for _, card in cards do
			local info = if state then state.places[card.place.id] else nil
			local here = state ~= nil and state.here == card.place.id
			local active = state ~= nil and state.target == card.place.id
			local locked = info ~= nil and not info.open and not here
			card.cover.Visible = locked
			card.reason.Text = if locked then info.reason or TEXT.locked else ""
			card.view.ImageColor3 = if locked then Color3.fromRGB(95, 95, 115) else WHITE
			card.chip.Visible = here or active
			card.chipText.Text = if here then TEXT.here else TEXT.active
		end
	end
	--- Für die Vorschau im Edit-Modus.
	handle.render = function(newState)
		state = newState
		render()
	end

	handle.open = function()
		if not pictured then
			pictured = true
			task.spawn(function()
				-- ein Bild je Schritt, damit das Öffnen am Handy nicht stockt
				for _, card in cards do
					if not picture(card) then
						pictured = false
					end
					task.wait()
				end
			end)
		end
		render()
		win.open()
		task.spawn(function()
			local called, answer = Remotes.invoke("Travel", "GetState")
			if called and type(answer) == "table" then
				handle.render(answer)
			end
		end)
	end
	handle.close = function()
		win.close()
	end
	handle.isOpen = win.isOpen
	return handle
end
