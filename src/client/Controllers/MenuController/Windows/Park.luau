--!nonstrict
--[[
	Windows/Park.luau – Park-Fenster (Agent 28).

	Zwei Teile:
	  1. Park-Liste (öffnet die Parkzone in der Lobby): alle Parks im Server mit Park-Wert und Anzahl Dinos,
	     "Besuchen", "Mein Park", "Zurück zur Lobby". Daten: ParkController.getParkList().
	  2. Park-Terminal (13.12.2026, Wunsch des Nutzers; neue Tafel im Stil UIStyle/Kit wie Team/Inventar): öffnet sich
	     am Terminal vor dem eigenen Park (ParkController.SlotSelected("terminal")). Oben 10 Plätze (Config.Park.slotCount)
	     mit den ausgestellten Dinos, darunter alle eigenen Dinos. Tippen auf einen Dino stellt ihn aus oder nimmt ihn
	     heraus; Tippen auf einen Platz wählt ihn (der nächste Dino ersetzt ihn); X räumt den Platz. Fuss: "Beste
	     ausstellen", "Alle heraus", "Parks". Jede Änderung geht als ganze Liste an den Server (Park.SetDisplay,
	     nacheinander); der Server prüft Besitz, Handel, Limit und Rate-Limit.

	Der Server entscheidet alles (Besitz, Platz frei, nicht im Handel/Kampf). Antworten kommen über
	ParkController.Results und werden als Meldung gezeigt (docs/systeme/Park.md).

	Öffnen: ctx.open("Park")                              -- Liste
	        ctx.open("Park", { slot = "terminal" })        -- Terminal (aus dem Controller-Signal; jede slot-Angabe)
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIStyle = script.Parent.Parent.Parent.Parent.UIStyle
local NewKit = require(UIStyle.Kit)
local NewTheme = require(UIStyle.Theme)
local DinoCards = require(UIStyle.Screens.Inventar.DinoCards)
local DinoGrid = require(UIStyle.Screens.Inventar.DinoGrid)
local ParkConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Park"))

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	rowHeight = 90,
	--- Mindestabstand zwischen zwei Listenabfragen (der Server begrenzt auf 1/s).
	refreshGap = 2,
	searchDebounce = 0.25,
	--- Terminal-Tafel (13.12.2026): Grösse (Panel.fit verkleinert auf kleinen Bildschirmen), Karten im Raster.
	terminalSize = Vector2.new(1000, 640),
	cardWidth = 132,
	cardWidthCompact = 92,
	slotGap = 8,
	bestWidth = 250,
	clearWidth = 210,
	parksWidth = 180,
}

return function(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local State = ctx.State
	local Util = ctx.Util
	local CardGrid = ctx.CardGrid

	local localPlayer = Players.LocalPlayer
	local compact = Kit.isCompact()

	local controller = nil
	local connected = false
	local lastFetch = -1000
	local fetching = false
	local parks = nil

	local listFrame = nil
	local locationLabel = nil
	local returnButton = nil
	local statusLabel = nil
	local refreshButton = nil

	local terminal = nil -- Tafel, wird beim ersten Öffnen gebaut

	local win = NewKit.panel({
		family = "economy",
		size = Vector2.new(840, 570),
		title = "Parks",
		icon = "park",
		name = "Park",
	})
	local handle = {}

	---------------------------------------------------------------------------
	-- Controller
	---------------------------------------------------------------------------
	local function locationText(): (string, boolean)
		if controller == nil then
			return "Ort: Lobby", false
		end
		local ok, kind, ownerUserId, ownerName = pcall(controller.getLocation)
		if ok and kind == "Park" then
			if ownerUserId == localPlayer.UserId then
				return "Mein Park", true
			end
			return `Bei {ownerName or "?"}`, true
		end
		return "Lobby", false
	end

	local function updateLocation()
		if locationLabel == nil then
			return
		end
		local text, inPark = locationText()
		locationLabel.Text = text
		returnButton.setEnabled(inPark)
	end

	local closeTerminal
	local onTerminalResult

	local function ensureController(): boolean
		if controller == nil then
			controller = ctx.getController("ParkController")
		end
		if controller == nil then
			return false
		end
		if not connected then
			connected = true
			pcall(function()
				controller.Results:Connect(function(action, ok, message)
					local quiet = action == "SetDisplay" and ok and terminal ~= nil and not terminal.wantToast()
					if type(message) == "string" and message ~= "" and not quiet then
						Kit.toast(message, if ok then "success" else "warning")
					end
					if ok then
						if action == "Visit" or action == "Return" then
							win.close()
							closeTerminal()
						end
					end
					if action == "SetDisplay" or action == "Place" or action == "Remove" then
						onTerminalResult(ok)
					end
					updateLocation()
				end)
				controller.LocationChanged:Connect(function()
					updateLocation()
					if win.isOpen() then
						handle.refresh(true)
					end
				end)
			end)
		end
		return true
	end

	---------------------------------------------------------------------------
	-- Park-Liste
	---------------------------------------------------------------------------
	local C = NewTheme.colors
	local function fitText(parent, name, value, pos, bounds, maxSize, color)
		local text = NewKit.text({
			Name = name, text = value, size = maxSize, color = color,
			Position = pos, Size = bounds, align = "Left", font = "title",
			TextScaled = true, TextWrapped = false, textStroke = if maxSize > 20 then 3 else 2,
		},parent)
		NewKit.new("UITextSizeConstraint",{MaxTextSize = maxSize, MinTextSize = 8},text)
		return text
	end

	local function addParkRow(parent, entry, index: number)
		local mine = entry.isSelf == true or (localPlayer ~= nil and entry.userId == localPlayer.UserId)
		local narrow = win.size().X < 540
		local row = NewKit.new("Frame", {
			Name = "Park_" .. tostring(entry.userId), LayoutOrder = index,
			Size = UDim2.new(1, 0, 0, SETTINGS.rowHeight),
			BackgroundColor3 = C.white, corner = 13,
			gradient = if mine then {top = Color3.fromRGB(59,166,68),bottom = Color3.fromRGB(25,103,61)}
				else {top = Color3.fromRGB(65,104,160),bottom = Color3.fromRGB(36,53,97)},
			stroke = { color = C.outline, thickness = 3 },
		},parent)
		NewKit.studs(row,math.max(1,win.size().X-50),SETTINGS.rowHeight,.91,1)
		local portrait = if narrow then 44 else 62
		local face = NewKit.new("ImageLabel",{
			Name = "Avatar", Position = UDim2.new(0,12,.5,0), AnchorPoint = Vector2.new(0,.5),
			Size = UDim2.fromOffset(portrait,portrait), BackgroundColor3 = if mine then Color3.fromRGB(176,242,77) else Color3.fromRGB(81,188,255),
			Image = "rbxthumb://type=AvatarHeadShot&id="..tostring(entry.userId).."&w=150&h=150",
			corner = 11, stroke = {color = C.outline,thickness = 3}, ZIndex = 2,
		},row)
		local rank = NewKit.new("Frame",{
			Name = "Rank", Position = UDim2.fromOffset(-7,-8), Size = UDim2.fromOffset(36,23),
			BackgroundColor3 = C.white, gradient = if index == 1 then NewTheme.buttons.amber else NewTheme.buttons.info,
			corner = 7, stroke = {color = C.outline,thickness = 2}, ZIndex = 3,
		},face)
		NewKit.text({text = "#" .. tostring(index), size = 16, Size = UDim2.fromScale(1,1)},rank)
		local x = portrait + 26
		local w = if narrow then 94 else 160
		local width = -x-w-26
		local name = tostring(entry.name or "?")
		local n = entry.dinoCount or 0
		local score = Kit.fmt.int(entry.parkScore or 0)
		local info = Kit.fmt.int(n) .. (if n == 1 then " Dino" else " Dinos")
		fitText(row,"Name",name,UDim2.fromOffset(x,8),UDim2.new(1,width,0,32),28,C.white)
		if narrow then
			fitText(row,"Score",score.." Punkte",UDim2.fromOffset(x,41),UDim2.new(1,width,0,19),17,Color3.fromRGB(255,230,80))
			fitText(row,"Count",info,UDim2.fromOffset(x,62),UDim2.new(1,width,0,18),16,C.white)
		else
			NewKit.icon("dino",25,row,{Position=UDim2.fromOffset(x,48)})
			fitText(row,"Count",info,UDim2.fromOffset(x+30,47),UDim2.fromOffset(90,26),19,C.white)
			NewKit.icon("star",25,row,{Position=UDim2.fromOffset(x+125,48)})
			fitText(row,"Score",score.." Punkte",UDim2.fromOffset(x+156,47),UDim2.new(1,width-156,0,26),20,Color3.fromRGB(255,230,80))
		end
		NewKit.button({
			parent = row, name = "Visit", text = if mine then "Mein Park" else "Besuchen",
			color = if mine then "confirm" else "info", size = Vector2.new(w,50),
			textSize = if narrow then 15 else 22, anchor = Vector2.new(1,.5), position = UDim2.new(1,-12,.5,0),
			onClick = function()
				if controller then pcall(controller.visit,entry.userId) end
			end,
		})
	end

	-- Auf kleinen Servern nur den Platz der tatsächlichen Einträge belegen.
	-- Panel.size() enthält die vom Kit an den Bildschirm angepasste Obergrenze.
	local function fitListHeight()
		local limit = win.size()
		local rows = math.max(1, if parks then #parks else 0)
		local listHeight = rows * SETTINGS.rowHeight + (rows-1)*12 + 16
		local h = math.min(limit.Y, 56 - win.body.Size.Y.Offset + listHeight)
		win.holder.Size = UDim2.fromOffset(limit.X,h)
	end

	local function renderList()
		if listFrame == nil then
			return
		end
		fitListHeight()
		NewKit.clear(listFrame)
		if parks == nil then
			statusLabel.Text = if fetching then "Lade Parks ..." else "Die Park-Liste ist gerade nicht erreichbar."
			statusLabel.Visible = true
			return
		end
		if #parks == 0 then
			statusLabel.Text = "Noch keine Parks offen."
			statusLabel.Visible = true
			return
		end
		statusLabel.Visible = false
		for index, entry in parks do
			addParkRow(listFrame, entry, index)
		end
	end

	function handle.refresh(force: boolean?)
		if not ensureController() then
			parks = nil
			renderList()
			statusLabel.Text = "Der Park ist noch nicht bereit."
			return
		end
		if fetching then
			return
		end
		if not force and os.clock() - lastFetch < SETTINGS.refreshGap then
			return
		end
		fetching = true
		lastFetch = os.clock()
		renderList()
		task.spawn(function()
			local ok, result = pcall(controller.getParkList)
			fetching = false
			if ok and type(result) == "table" then
				parks = result
			elseif parks == nil then
				parks = nil
			end
			if win.isOpen() then
				renderList()
			end
		end)
	end

	---------------------------------------------------------------------------
	-- Park-Terminal (13.12.2026): bis zu slotCount Dinos ausstellen
	---------------------------------------------------------------------------
	local SLOTS = ParkConfig.slotCount
	--- Park zum Ausbauen (14.12.2026): freie Plätze = Dino-Zahl der Parkfläche, der Rest ist gesperrt.
	local function cap(): number
		if controller and controller.getMyCapacity then
			return math.min(SLOTS, controller.getMyCapacity())
		end
		return SLOTS
	end

	--- Ausgestellte Dinos in Platz-Reihenfolge (Lücken werden zusammengeschoben).
	local function placedList(): { string }
		local list = {}
		local map = if controller then controller.getMyPlacements() else {}
		for i = 1, SLOTS do
			local uid = map[ParkConfig.slotKey(i)]
			if type(uid) == "string" then
				table.insert(list, uid)
			end
		end
		return list
	end

	local function buildTerminal()
		DinoCards.configure({
			preview3D = function()
				return State.getSetting("preview3D") ~= false
			end,
		})
		local t = {}
		local display: { string } = placedList()
		local activeSlot: number? = nil
		local search = ""
		local saving = false
		local queued: { string }? = nil
		local toastNext = false
		local slotWidgets = {}
		local strip, grid

		local function saveDisplay(list: { string }, announce: boolean?)
			display = list
			if announce then
				toastNext = true
			end
			t.render()
			if saving then
				queued = list
				return
			end
			saving = true
			task.spawn(function()
				local toSend: { string }? = list
				while toSend do
					queued = nil
					if controller then
						pcall(controller.setDisplay, toSend)
					end
					task.wait(0.25) -- Server-Grenze: 5 Änderungen pro Sekunde
					toSend = queued
				end
				saving = false
			end)
		end

		function t.wantToast(): boolean
			local want = toastNext
			toastNext = false
			return want
		end

		function t.onResult(ok: boolean)
			if not ok then
				-- Server hat abgelehnt: zurück zum echten Stand
				task.delay(0.3, function()
					display = placedList()
					t.render()
				end)
			end
		end

		local panel = NewKit.panel({
			name = "ParkTerminal",
			title = "Mein Park",
			icon = "park",
			family = "economy",
			size = SETTINGS.terminalSize,
			info = "",
			infoIcon = "dino",
			footer = {
				{
					name = "Best",
					text = "Beste wählen",
					icon = "star",
					color = "confirm",
					size = Vector2.new(SETTINGS.bestWidth, NewTheme.sizes.buttonHeight),
					onClick = function()
						t.best()
					end,
				},
				{
					name = "Clear",
					text = "Alle raus",
					icon = "trash",
					color = "deny",
					size = Vector2.new(SETTINGS.clearWidth, NewTheme.sizes.buttonHeight),
					onClick = function()
						if #display == 0 then
							return
						end
						activeSlot = nil
						saveDisplay({}, true)
					end,
				},
				{
					name = "Parks",
					text = "Parks",
					icon = "park",
					color = "info",
					size = Vector2.new(SETTINGS.parksWidth, NewTheme.sizes.buttonHeight),
					onClick = function()
						t.panel.close()
						win.open()
						updateLocation()
						handle.refresh(true)
					end,
				},
			},
		})
		t.panel = panel
		local body: Frame = panel.body

		-- Reihe mit den Plätzen
		local stripLabel: TextLabel = NewKit.text({
			Name = "StripTitle",
			text = "Deine Dinos",
			font = "title",
			size = NewTheme.textSize.body + 2,
			align = "Left",
			Size = UDim2.new(1, 0, 0, 26),
		}, body)
		strip = NewKit.new("ScrollingFrame", {
			Name = "Slots",
			Position = UDim2.fromOffset(0, 28),
			Size = UDim2.new(1, 0, 0, 160),
			BackgroundTransparency = 1,
			ScrollBarThickness = 4,
			ScrollingDirection = Enum.ScrollingDirection.X,
			AutomaticCanvasSize = Enum.AutomaticSize.None,
			CanvasSize = UDim2.new(),
		}, body)

		local function onSlotTapped(index: number)
			activeSlot = if activeSlot == index then nil else index
			t.render()
		end

		local function removeAt(index: number)
			local list = table.clone(display)
			if list[index] == nil then
				return
			end
			table.remove(list, index)
			activeSlot = nil
			saveDisplay(list)
		end

		for index = 1, SLOTS do
			local frame: Frame = NewKit.new("Frame", {
				Name = "Slot" .. index,
				LayoutOrder = index,
				Size = UDim2.fromOffset(100, 130),
			}, strip)
			local cell = DinoCards.cell({
				parent = frame,
				width = 100,
				flags = false,
				showEquipped = false,
				onClick = function()
					onSlotTapped(index)
				end,
			})
			local empty: TextButton = NewKit.new("TextButton", {
				Name = "Empty",
				Text = "",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = NewTheme.colors.white,
				gradient = {top = Color3.fromRGB(52,119,154), bottom = Color3.fromRGB(25,60,100)},
				BackgroundTransparency = 0,
				corner = NewTheme.corner.card,
				textStroke = false,
			}, frame)
			local emptyStroke = Instance.new("UIStroke")
			emptyStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			emptyStroke.Color = NewTheme.colors.fieldStroke
			emptyStroke.Thickness = NewTheme.stroke.card
			emptyStroke.Parent = empty
			NewKit.studs(empty,100,125,.87,1)
			local plus: TextLabel = NewKit.text({
				Name = "Plus",
				text = "+",
				font = "title",
				size = 40,
				color = Color3.fromRGB(164,237,255),
				Size = UDim2.new(1, 0, .9, 0),
			}, empty)
			NewKit.fx.interactive(empty, empty, nil)
			empty.Activated:Connect(function()
				NewKit.sound("click")
				onSlotTapped(index)
			end)
			local badge: TextLabel = NewKit.text({
				Name = "Number",
				text = tostring(index),
				font = "title",
				size = NewTheme.textSize.body,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, 14, 1, -15),
				Size = UDim2.fromOffset(26, 26),
				BackgroundColor3 = NewTheme.colors.white,
				BackgroundTransparency = 0,
				corner = NewTheme.corner.round,
				stroke = { color = NewTheme.colors.outline, thickness = NewTheme.stroke.badge + 1 },
				gradient = NewTheme.buttons.info,
				ZIndex = 20,
			}, frame)
			local removeHolder = NewKit.new("Frame",{Name="Remove",AnchorPoint=Vector2.new(1,0),Position=UDim2.new(1,-2,0,2),Size=UDim2.fromOffset(30,30),ZIndex=25},frame)
			local removeScale = NewKit.new("UIScale",{},removeHolder)
			local removeButton = NewKit.closeButton({
				parent = removeHolder,
				size = 30,
				anchor = Vector2.new(0.5, 0.5),
				position = UDim2.new(1, -15, 0, 15),
				zIndex = 25,
				onClick = function()
					removeAt(index)
				end,
			})
			slotWidgets[index] = {
				frame = frame,
				cell = cell,
				empty = empty,
				emptyStroke = emptyStroke,
				plus = plus,
				badge = badge,
				remove = removeButton,
				removeScale = removeScale,
			}
		end

		-- Suche + Raster mit allen eigenen Dinos
		local gridTop = 28 + 160 + NewTheme.spacing.s
		local searchH = if compact then NewTheme.sizes.searchHeightCompact else NewTheme.sizes.searchHeight
		local hint: TextLabel = NewKit.text({
			Name = "Hint",
			text = "Dino antippen, um ihn rein- oder rauszuholen.",
			size = NewTheme.textSize.small + 1,
			color = NewTheme.colors.textDim,
			align = "Left",
			Position = UDim2.fromOffset(0, gridTop),
			Size = UDim2.new(1, -(if compact then 190 else 270), 0, searchH),
			TextWrapped = true,
		}, body)
		NewKit.new("UITextSizeConstraint",{MaxTextSize = 18, MinTextSize = 9},hint)
		NewKit.search({
			parent = body,
			height = searchH,
			size = UDim2.fromOffset(if compact then 180 else 260, searchH),
			position = UDim2.new(1, -(if compact then 180 else 260), 0, gridTop),
			placeholder = "Suchen ...",
			onChanged = function(text)
				search = text
				task.delay(SETTINGS.searchDebounce, function()
					if search == text and panel.isOpen() then
						t.refreshGrid(false)
					end
				end)
			end,
		})
		local fieldTop = gridTop + searchH + NewTheme.spacing.s
		local field: Frame = NewKit.new("Frame", {
			Name = "Field",
			Position = UDim2.fromOffset(0, fieldTop),
			Size = UDim2.new(1, 0, 1, -fieldTop),
			BackgroundColor3 = NewTheme.colors.field,
			BackgroundTransparency = 0.15,
			corner = NewTheme.corner.field,
			stroke = { color = NewTheme.colors.fieldStroke, thickness = NewTheme.stroke.field },
		}, body)

		local function onPickDino(dino)
			if dino.inTrade then
				Kit.toast("Dieser Dino liegt in einem Handel.", "warning")
				return
			end
			local list = table.clone(display)
			local existing = table.find(list, dino.uid)
			if existing then
				table.remove(list, existing)
				activeSlot = nil
				saveDisplay(list)
				return
			end
			if activeSlot and activeSlot > cap() then
				activeSlot = nil
			end
			if activeSlot and activeSlot <= #list then
				list[activeSlot] = dino.uid
				activeSlot = nil
				saveDisplay(list)
			elseif #list < cap() then
				table.insert(list, dino.uid)
				activeSlot = nil
				saveDisplay(list)
			else
				Kit.toast(`Dein Park ist voll ({cap()}/{cap()}). Vergrössere den Park am Kauf-Feld für mehr Platz, oder tippe zuerst auf den Platz, den du ersetzen willst.`, "warning")
			end
		end

		grid = DinoGrid.new({
			parent = field,
			position = UDim2.fromOffset(2, 2),
			size = UDim2.new(1, -4, 1, -4),
			targetWidth = function() return if panel.size().Y < 445 then 83 elseif compact then SETTINGS.cardWidthCompact else SETTINGS.cardWidth end,
			pad = 6,
			emptyText = "Keine Dinos gefunden.",
			makeCell = function(parent)
				return DinoCards.cell({
					parent = parent,
					showEquipped = false,
					onClick = onPickDino,
					state = function(dino)
						return { selected = table.find(display, dino.uid) ~= nil, dimmed = dino.inTrade == true }
					end,
				})
			end,
		})

		local function sortedDinos(): { any }
			local needle = string.lower(search)
			local list = {}
			for _, dino in State.getDinos() do
				if needle == "" or string.find(string.lower(DinoCards.name(dino)), needle, 1, true) then
					table.insert(list, dino)
				end
			end
			table.sort(list, function(a, b)
				local ia, ib = table.find(display, a.uid), table.find(display, b.uid)
				if (ia ~= nil) ~= (ib ~= nil) then
					return ia ~= nil
				end
				if (a.rarityOrder or 0) ~= (b.rarityOrder or 0) then
					return (a.rarityOrder or 0) > (b.rarityOrder or 0)
				end
				if (a.level or 1) ~= (b.level or 1) then
					return (a.level or 1) > (b.level or 1)
				end
				return tostring(a.uid) < tostring(b.uid)
			end)
			return list
		end

		--- Die "coolsten" Dinos: Seltenheit, dann Variante, dann Level; nichts im Handel.
		function t.best()
			local list = {}
			for _, dino in State.getDinos() do
				if not dino.inTrade then
					table.insert(list, dino)
				end
			end
			if #list == 0 then
				Kit.toast("Du hast noch keine Dinos zum Ausstellen.", "warning")
				return
			end
			table.sort(list, function(a, b)
				if (a.rarityOrder or 0) ~= (b.rarityOrder or 0) then
					return (a.rarityOrder or 0) > (b.rarityOrder or 0)
				end
				local va = a.variant ~= nil and a.variant ~= "None"
				local vb = b.variant ~= nil and b.variant ~= "None"
				if va ~= vb then
					return va
				end
				if (a.level or 1) ~= (b.level or 1) then
					return (a.level or 1) > (b.level or 1)
				end
				return tostring(a.uid) < tostring(b.uid)
			end)
			local picks = {}
			for i = 1, math.min(cap(), #list) do
				picks[i] = list[i].uid
			end
			activeSlot = nil
			NewKit.sound("claim")
			saveDisplay(picks, true)
		end

		local footerScale = NewKit.new("UIScale",{},panel.footer)
		local function portrait(sw)
			local face = sw.cell.card.button:FindFirstChild("Face")
			if not face then return end
			local small = sw.frame.Size.X.Offset < 70
			for _,name in {"Stats","Level","Rarity","Variant"} do
				local label = face:FindFirstChild(name)
				if label and label:IsA("GuiObject") then label.Visible = false end
			end
			local name = face:FindFirstChild("DinoName")
			if name then
				name.Visible = not small
				name.Position = UDim2.fromScale(.5,.79)
				name.Size = UDim2.fromScale(.94,.17)
			end
			local image = face:FindFirstChild("ImageArea")
			if image then
				image.Position = UDim2.fromScale(.5,if small then .36 else .27)
				image.Size = UDim2.fromScale(.96,if small then .61 else .51)
			end
		end

		local function layoutStrip()
			local size = panel.size()
			local bodyW = size.X + body.Size.X.Offset
			local bodyH = size.Y + body.Size.Y.Offset
			local short = size.Y < 445
			local split = short and bodyW >= 485
			local columns = if split then math.ceil(SLOTS/2) else SLOTS
			local gap = SETTINGS.slotGap
			local w = math.floor((bodyW - (SLOTS - 1) * gap - 8) / SLOTS)
			footerScale.Scale = math.min(1,(size.X-24)/(SETTINGS.bestWidth+SETTINGS.clearWidth+SETTINGS.parksWidth+2*NewTheme.spacing.m))
			if split then
				local maxW = (bodyW*.49 - (columns-1)*gap - 8)/columns
				local maxH = (bodyH-searchH-24-gap)/2
				w = math.floor(math.clamp(math.min(maxW,maxH/DinoCards.ASPECT),44,68))
			else
				w = if short then math.clamp(w,46,54) else math.max(68,w)
			end
			local h = math.floor(w * DinoCards.ASPECT)
			local span = columns*(w+gap)-gap+8
			local left = if split then span+12 else 0
			local stripTop = if split then searchH+6 elseif short then 0 else 29
			local stripH = if split then bodyH-stripTop else h+10
			stripLabel.Visible = not short
			strip.Position = UDim2.fromOffset(0,stripTop)
			strip.Size = UDim2.new(if split then 0 else 1,if split then span else 0,0,stripH)
			strip.ScrollingDirection = if split then Enum.ScrollingDirection.Y else Enum.ScrollingDirection.X
			strip.CanvasSize = UDim2.fromOffset(span,if split then 2*h+gap+8 else h+8)
			for i,sw in slotWidgets do
				sw.frame.Position = UDim2.fromOffset(4+((i-1)%columns)*(w+gap),4+math.floor((i-1)/columns)*(h+gap))
				sw.frame.Size = UDim2.fromOffset(w,h)
				sw.cell.setWidth(w)
				sw.plus.TextSize = math.floor(h*.35)
				sw.removeScale.Scale = if w < 70 then .72 else .90
				local badge = if w < 70 then 16 else 21
				sw.badge.Size = UDim2.fromOffset(badge,badge)
				sw.badge.Position = UDim2.fromOffset(badge/2+2,badge/2+2)
				sw.badge.TextSize = badge-5
				portrait(sw)
			end
			local top = if split then 0 else stripTop+stripH+gap
			local searchWidth = if split then bodyW-left else math.min(260,math.floor(bodyW*.43))
			hint.TextScaled = true
			hint.Size = UDim2.new(1,-searchWidth-12,0,searchH)
			hint.Position = UDim2.fromOffset(0,top)
			local searchBox = body:FindFirstChild("Search")
			if searchBox and searchBox:IsA("GuiObject") then
				searchBox.Size = UDim2.fromOffset(searchWidth,searchH)
				searchBox.Position = UDim2.new(1,-searchWidth,0,top)
			end
			local ft = top+searchH+gap
			field.Position = UDim2.fromOffset(left,ft)
			field.Size = UDim2.new(1,-left,1,-ft)
		end
		panel.onResize(function()
			layoutStrip()
		end)

		function t.render()
			for index, w in slotWidgets do
				local uid = display[index]
				local dino = if uid then State.getDino(uid) else nil
				local active = activeSlot == index
				w.cell.button.Visible = dino ~= nil
				if dino then
					w.cell.set(dino)
					portrait(w)
				end
				w.empty.Visible = dino == nil
				local locked = index > cap()
				w.plus.Text = if locked then "🔒" else "+"
				w.empty.BackgroundTransparency = if locked then 0.55 else 0
				w.emptyStroke.Color = if active then NewTheme.colors.accent else NewTheme.colors.fieldStroke
				w.emptyStroke.Thickness = if active then 4 else NewTheme.stroke.card
				local cardFace = w.cell.card.button:FindFirstChild("Face")
				local outline = cardFace and cardFace:FindFirstChild("Outline")
				if outline and outline:IsA("UIStroke") then
					outline.Color = if active then NewTheme.colors.accent else NewTheme.colors.outline
					outline.Thickness = if active then 5 else NewTheme.stroke.card
				end
				w.remove.button.Visible = dino ~= nil
			end
			stripLabel.Text = if activeSlot then `Platz {activeSlot} ausgewählt` else "Deine Dinos im Park"
			panel.setInfo(`{#display}/{cap()}`)
			if activeSlot then
				hint.Text = `Wähle einen Dino für Platz {activeSlot}.`
				hint.TextColor3 = NewTheme.colors.accent
			else
				hint.Text = "Dino antippen, um ihn rein- oder rauszuholen."
				hint.TextColor3 = NewTheme.colors.textDim
			end
			grid.refreshStates()
		end

		function t.refreshGrid(keepScroll: boolean?)
			grid.setItems(sortedDinos(), keepScroll)
		end

		function t.open()
			display = placedList()
			activeSlot = nil
			panel.open()
			layoutStrip()
			DinoCards.measure()
			t.refreshGrid(false)
			t.render()
			task.spawn(function()
				State.refreshInventory()
			end)
		end

		State.on("inventory", function()
			if panel.isOpen() then
				t.refreshGrid(true)
				t.render()
			end
		end)
		if controller then
			pcall(function()
				controller.MyStateChanged:Connect(function()
					if panel.isOpen() and not saving and queued == nil then
						display = placedList()
						t.render()
					end
				end)
			end)
		end
		return t
	end

	local function openTerminal()
		if not ensureController() then
			Kit.toast("Der Park ist noch nicht bereit.", "warning")
			return
		end
		if terminal == nil then
			terminal = buildTerminal()
		end
		win.close()
		terminal.open()
	end

	closeTerminal = function()
		if terminal and terminal.panel.isOpen() then
			terminal.panel.close()
		end
	end

	onTerminalResult = function(ok: boolean)
		if terminal then
			terminal.onResult(ok)
		end
	end

	---------------------------------------------------------------------------
	-- Aufbau der Liste
	---------------------------------------------------------------------------
	local content = win.body
	local bar = NewKit.new("Frame",{Name = "Bar",Size = UDim2.new(1,0,0,50)},content)
	locationLabel = fitText(bar,"Location","Lobby",UDim2.fromOffset(5,1),UDim2.new(.43,-10,0,46),23,C.white)
	local actions = NewKit.new("Frame",{Name = "Actions",Size = UDim2.fromOffset(286,48),Position = UDim2.new(1,-2,0,0),AnchorPoint = Vector2.new(1,0)},bar)
	refreshButton = NewKit.button({
		parent = actions, name = "Refresh", text = "Neu laden", color = "amber",
		size = Vector2.new(136,44), textSize = 18, position = UDim2.fromOffset(0,1),
		onClick = function() handle.refresh(false) end,
	})
	returnButton = NewKit.button({
		parent = actions, name = "Return", text = "Zur Lobby", color = "info",
		size = Vector2.new(136,44), textSize = 18, anchor = Vector2.new(1,0),position = UDim2.new(1,-3,0,1),
		onClick = function()
			if controller then pcall(controller.returnToLobby) end
		end,
	})
	returnButton.setEnabled(false)
	listFrame = NewKit.new("ScrollingFrame",{
		Name = "Parks",Position = UDim2.fromOffset(0,56),Size = UDim2.new(1,0,1,-56),
		ScrollBarThickness = 5,AutomaticCanvasSize = Enum.AutomaticSize.Y,
		list = {dir = "V",gap = 12}, pad = {l=6,r=12,t=6,b=8},
	},content)
	statusLabel = NewKit.text({
		Name = "Status", AnchorPoint = Vector2.new(.5,.5),Position = UDim2.fromScale(.5,.6),
		Size = UDim2.new(.9,0,0,60),text = "",color = C.textDim,size = 21,TextWrapped = true,Visible = false,
	},content)
	local actionScale = NewKit.new("UIScale",{},actions)
	local previousNarrow
	local function layoutList()
		fitListHeight()
		local width = win.size().X
		local scale = math.clamp((width-50)/450,.5,1)
		actionScale.Scale = scale
		locationLabel.Size = UDim2.new(1,-28-272*scale,0,44*scale)
		local narrow = width < 540
		if previousNarrow ~= narrow and parks then renderList() end
		previousNarrow = narrow
	end
	win.onResize(layoutList)
	layoutList()

	handle.open = function(args)
		ensureController()
		if args and type(args.slot) == "string" then
			openTerminal()
			return
		end
		win.open()
		updateLocation()
		handle.refresh(true)
	end
	handle.close = function()
		win.close()
		closeTerminal()
	end
	handle.isOpen = function()
		return win.isOpen() or (terminal ~= nil and terminal.panel.isOpen())
	end
	return handle
end
