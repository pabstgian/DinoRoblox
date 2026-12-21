--!nonstrict
--[[
	Windows/Park.luau – Park-Fenster (Agent 28).

	Zwei Teile:
	  1. Park-Liste (öffnet die Parkzone in der Lobby): alle Parks im Server mit Park-Wert und Anzahl Dinos,
	     "Besuchen", "Mein Park", "Zurück zur Lobby". Daten: ParkController.getParkList().
	  2. Park-Terminal (13.12.2026, Wunsch des Nutzers; neue Tafel im Stil UIStyle/Kit wie Team/Inventar): öffnet sich
	     am Terminal vor dem eigenen Park (ParkController.SlotSelected("terminal")). Links die Plätze (Config.Park.slotCount)
	     mit den ausgestellten Dinos, rechts die übrigen eigenen Dinos (16.12.2026). Tippen auf einen Dino stellt ihn aus oder nimmt ihn
	     heraus; Tippen auf einen Platz wählt ihn (der nächste Dino ersetzt ihn); X räumt den Platz. Fuss: "Beste
	     ausstellen", "Alle heraus", "Parks". Jede Änderung geht als ganze Liste an den Server (Park.SetDisplay,
	     nacheinander); der Server prüft Besitz, Handel, Limit und Rate-Limit.

	21.12.2026: drei Parks (Config/ParkThemes: Dino, Drachen, Unterwasser). Oben in der Liste wählt man die Park-Art; ein
	noch gesperrter Park zeigt ein Schloss und sagt, was fehlt. Das Terminal gilt für den eigenen Park, in dem man steht.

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
local VariantsConfig = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Variants")) :: any

--- 19.12.2026 (Wunsch des Nutzers): Sortierung der Dinos im Park-Terminal. "variant" = Galaxy, Neon, Shadow, Rainbow,
--- Shiny, Gold, normal (Config/Variants order).
local SORTS = {
	{ id = "rarity", text = "Rarity" },
	{ id = "variant", text = "Variant" },
	{ id = "level", text = "Level" },
}
local function variantRank(dino: any): number
	local def = VariantsConfig.byId[dino.variant or "None"]
	return (def and def.order) or 0
end
local ParkConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Park"))
local ParkThemes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ParkThemes"))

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
	local chosen = "dino" -- gewählte Park-Art der Liste (Config/ParkThemes)
	local renderTabs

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
			return "Location: Lobby", false
		end
		local ok, kind, ownerUserId, ownerName = pcall(controller.getLocation)
		if ok and kind == "Park" then
			local id = controller.getLocationTheme() or "dino"
			local name = ParkThemes.themes[id].name
			if ownerUserId == localPlayer.UserId then
				return if id == "dino" then "My Park" else `My {name}`, true
			end
			return if id == "dino" then `At {ownerName or "?"}'s` else `At {ownerName or "?"}'s {name}`, true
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
			Name = "Park_" .. tostring(entry.userId) .. "_" .. (entry.theme or "dino"), LayoutOrder = index,
			Size = UDim2.new(1, 0, 0, SETTINGS.rowHeight),
			BackgroundColor3 = C.white, corner = 13,
			gradient = if mine then {top = Color3.fromRGB(59,166,68),bottom = Color3.fromRGB(25,103,61)}
				else {top = NewTheme.colors.field, bottom = NewTheme.colors.fieldStroke},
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
		-- 16.12.2026: Daumen hoch des Parks (gesamt)
		local likes = "👍 " .. Kit.fmt.int(entry.likes or 0)
		fitText(row,"Name",name,UDim2.fromOffset(x,8),UDim2.new(1,width,0,32),28,C.white)
		if narrow then
			fitText(row,"Score",score.." points",UDim2.fromOffset(x,41),UDim2.new(1,width,0,19),17,Color3.fromRGB(255,230,80))
			fitText(row,"Count",info .. "  " .. likes,UDim2.fromOffset(x,62),UDim2.new(1,width,0,18),16,C.white)
		else
			NewKit.icon("dino",25,row,{Position=UDim2.fromOffset(x,48)})
			fitText(row,"Count",info,UDim2.fromOffset(x+30,47),UDim2.fromOffset(90,26),19,C.white)
			NewKit.icon("star",25,row,{Position=UDim2.fromOffset(x+125,48)})
			fitText(row,"Score",score.." points  " .. likes,UDim2.fromOffset(x+156,47),UDim2.new(1,width-156,0,26),20,Color3.fromRGB(255,230,80))
		end
		NewKit.button({
			parent = row, name = "Visit", text = if mine then "My Park" else "Visit",
			color = if mine then "confirm" else "info", size = Vector2.new(w,50),
			textSize = if narrow then 15 else 22, anchor = Vector2.new(1,.5), position = UDim2.new(1,-12,.5,0),
			onClick = function()
				if controller then pcall(controller.visit,entry.userId,entry.theme) end
			end,
		})
	end

	--- Einträge der gewählten Park-Art. Der eigene Park steht immer da, auch wenn er noch nie besucht wurde (der Server
	--- legt ihn beim ersten Besuch an).
	local function shownParks(): { any }
		local list = {}
		local mine = false
		for _, entry in parks or {} do
			if (entry.theme or "dino") == chosen then
				table.insert(list, entry)
				mine = mine or entry.userId == localPlayer.UserId
			end
		end
		if parks ~= nil and not mine and chosen ~= "dino" and ParkThemes.isOpen(chosen, localPlayer) then
			table.insert(list, { userId = localPlayer.UserId, name = localPlayer.DisplayName, theme = chosen, isSelf = true, dinoCount = 0, parkScore = 0, likes = 0 })
		end
		return list
	end
	--- Oberkante der Liste: unter der Zeile mit dem Ort und den Park-Knöpfen.
	local function tabHeight(): number
		return if win.size().X < 540 or compact then 38 else 46
	end
	local function listTop(): number
		return 56 + tabHeight() + 6
	end

	-- Auf kleinen Servern nur den Platz der tatsächlichen Einträge belegen.
	-- Panel.size() enthält die vom Kit an den Bildschirm angepasste Obergrenze.
	local function fitListHeight()
		local limit = win.size()
		local rows = math.max(1, #shownParks())
		local listHeight = rows * SETTINGS.rowHeight + (rows-1)*12 + 16
		local h = math.min(limit.Y, listTop() - win.body.Size.Y.Offset + listHeight)
		win.holder.Size = UDim2.fromOffset(limit.X,h)
	end

	local function renderList()
		if listFrame == nil then
			return
		end
		fitListHeight()
		renderTabs()
		NewKit.clear(listFrame)
		if parks == nil then
			statusLabel.Text = if fetching then "Loading parks ..." else "The park list can't be reached right now."
			statusLabel.Visible = true
			return
		end
		local shown = shownParks()
		if #shown == 0 then
			statusLabel.Text = "No parks open yet."
			statusLabel.Visible = true
			return
		end
		statusLabel.Visible = false
		for index, entry in shown do
			addParkRow(listFrame, entry, index)
		end
	end

	function handle.refresh(force: boolean?)
		if not ensureController() then
			parks = nil
			renderList()
			statusLabel.Text = "The park is not ready yet."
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
	--- 21.12.2026: Park-Art des offenen Terminals (steht beim Öffnen fest, auch wenn der Spieler danach reist).
	local terminalTheme = "dino"
	local function cap(): number
		if controller and controller.getMyCapacity then
			return math.min(SLOTS, controller.getMyCapacity(terminalTheme))
		end
		return SLOTS
	end

	--- 21.12.2026: Ausstellungsstücke liegen nicht im Inventar, darum beide Listen ansehen.
	local function lookup(uid: string): any?
		return State.getParkDino(uid) or State.getDino(uid)
	end
	--- Ausstellungsstück: steht seit einem Rebirth für immer im Park.
	local function isExhibit(uid: string?): boolean
		local dino = if uid then State.getParkDino(uid) else nil
		return dino ~= nil and dino.exhibit == true
	end

	--- Ausgestellte Dinos in Platz-Reihenfolge (Lücken werden zusammengeschoben).
	local function placedList(): { string }
		local list = {}
		local map = if controller then controller.getMyPlacements(terminalTheme) else {}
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
		local sortIndex = 1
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
				local theme = terminalTheme
				while toSend do
					queued = nil
					if controller then
						pcall(controller.setDisplay, toSend, theme)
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
			title = "My Park",
			icon = "park",
			family = "economy",
			size = SETTINGS.terminalSize,
			tall = true, -- 19.12.2026: am Handy ganze Höhe
			info = "",
			infoIcon = "dino",
			footer = {
				{
					name = "Best",
					text = "Pick best",
					icon = "star",
					color = "confirm",
					size = Vector2.new(SETTINGS.bestWidth, NewTheme.sizes.buttonHeight),
					onClick = function()
						t.best()
					end,
				},
				{
					name = "Clear",
					text = "Remove all",
					icon = "trash",
					color = "deny",
					size = Vector2.new(SETTINGS.clearWidth, NewTheme.sizes.buttonHeight),
					onClick = function()
						local stay = {}
						for _, uid in display do
							if isExhibit(uid) then
								table.insert(stay, uid)
							end
						end
						if #display == #stay then
							if #stay > 0 then
								Kit.toast("These dinos stay in your park for good. Tap X to release one.", "warning")
							end
							return
						end
						activeSlot = nil
						saveDisplay(stay, true)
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
						handle.open()
					end,
				},
			},
		})
		t.panel = panel
		local body: Frame = panel.body

		-- 16.12.2026 (Wunsch des Nutzers): links die Dinos im Park, rechts alle anderen eigenen Dinos.
		local function column(name: string): Frame
			return NewKit.new("Frame", {
				Name = name,
				BackgroundColor3 = NewTheme.colors.field,
				BackgroundTransparency = 0.15,
				corner = NewTheme.corner.field,
				stroke = { color = NewTheme.colors.fieldStroke, thickness = NewTheme.stroke.field },
			}, body)
		end
		local leftBox = column("ParkColumn")
		local rightBox = column("DinoColumn")
		local stripLabel: TextLabel = NewKit.text({
			Name = "StripTitle",
			text = "In the park",
			font = "title",
			size = NewTheme.textSize.body + 2,
			Position = UDim2.fromOffset(8, 4),
			Size = UDim2.new(1, -16, 0, 28),
			TextScaled = true,
		}, leftBox)
		NewKit.new("UITextSizeConstraint", { MaxTextSize = 22, MinTextSize = 10 }, stripLabel)
		strip = NewKit.new("ScrollingFrame", {
			Name = "Slots",
			BackgroundTransparency = 1,
			ScrollBarThickness = 4,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			AutomaticCanvasSize = Enum.AutomaticSize.None,
			CanvasSize = UDim2.new(),
		}, leftBox)
		local lockLabel: TextLabel = NewKit.text({
			Name = "Locked",
			text = "🔒 More slots: expand your park or buy +5 in the shop",
			size = NewTheme.textSize.small,
			color = NewTheme.colors.textDim,
			TextWrapped = true,
		}, strip)

		local function onSlotTapped(index: number)
			if isExhibit(display[index]) then
				Kit.toast("This dino stays in your park for good. Tap X to release it.", "warning")
				return
			end
			activeSlot = if activeSlot == index then nil else index
			t.render()
		end

		local function removeAt(index: number)
			local list = table.clone(display)
			if list[index] == nil then
				return
			end
			if isExhibit(list[index]) then
				local uid = list[index]
				Kit.confirm({
					title = "Release this dino?",
					message = `{DinoCards.name(lookup(uid))} will be gone for good. This frees one spot in your park.`,
					confirmText = "Release",
					cancelText = "Keep",
					kind = "danger",
					onConfirm = function()
						if controller then
							pcall(controller.release, uid)
						end
					end,
				})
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
				single = true, -- 19.12.2026: immer der echte Dino, nie der Platzhalter
				onClick = function()
					onSlotTapped(index)
				end,
			})
			local empty: TextButton = NewKit.new("TextButton", {
				Name = "Empty",
				Text = "",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = NewTheme.colors.white,
				gradient = {top = NewTheme.colors.field, bottom = NewTheme.colors.fieldStroke},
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

		-- Rechte Spalte: Überschrift, Suche, Raster der Dinos, die noch nicht im Park sind
		local searchH = if compact then NewTheme.sizes.searchHeightCompact else NewTheme.sizes.searchHeight
		local hint: TextLabel = NewKit.text({
			Name = "Hint",
			text = "Tap to display",
			font = "title",
			size = NewTheme.textSize.body + 2,
			align = "Left",
			Position = UDim2.fromOffset(10, 6),
			Size = UDim2.new(0.5, 0, 0, searchH),
			TextScaled = true,
		}, rightBox)
		NewKit.new("UITextSizeConstraint", { MaxTextSize = 20, MinTextSize = 9 }, hint)
		NewKit.search({
			parent = rightBox,
			height = searchH,
			size = UDim2.fromOffset(200, searchH),
			position = UDim2.new(1, -206, 0, 6),
			placeholder = "Search ...",
			onChanged = function(text)
				search = text
				task.delay(SETTINGS.searchDebounce, function()
					if search == text and panel.isOpen() then
						t.refreshGrid(false)
					end
				end)
			end,
		})
		local sortButton: any
		sortButton = NewKit.button({
			parent = rightBox,
			name = "Sort",
			text = SORTS[sortIndex].text,
			icon = "sort",
			color = "info",
			size = Vector2.new(130, searchH),
			position = UDim2.new(1, -342, 0, 6),
			textSize = if compact then 14 else 17,
			onClick = function()
				sortIndex = sortIndex % #SORTS + 1
				sortButton.setText(SORTS[sortIndex].text)
				t.refreshGrid(false)
			end,
		})
		local field: Frame = NewKit.new("Frame", {
			Name = "Field",
			Position = UDim2.fromOffset(2, searchH + 12),
			Size = UDim2.new(1, -4, 1, -(searchH + 14)),
			BackgroundTransparency = 1,
		}, rightBox)

		--- Andere eigene Park-Art, in der dieser Dino gerade steht (nil = keine).
		local function otherPark(uid: string): string?
			local theme = if controller then controller.themeOfDino(uid) else nil
			return if theme ~= nil and theme ~= terminalTheme then theme else nil
		end
		local function movedToast(from: string?)
			if from then
				Kit.toast(`Moved here from your {ParkThemes.themes[from].name}.`, "success")
			end
		end

		local function onPickDino(dino)
			if dino.vault then
				Kit.toast(`Is in the vault. Free from {dino.vault}.`, "warning")
				return
			end
			if dino.inTrade then
				Kit.toast("This dino is in a trade.", "warning")
				return
			end
			-- steht der Dino in einem anderen eigenen Park, zieht er um (der Server nimmt ihn dort heraus)
			local from = otherPark(dino.uid)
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
				movedToast(from)
			elseif #list < cap() then
				table.insert(list, dino.uid)
				activeSlot = nil
				saveDisplay(list)
				movedToast(from)
			else
				Kit.toast(`Your park is full ({cap()}/{cap()}). Expand the park at the buy pad, buy +5 slots in the shop, or first tap the slot you want to replace.`, "warning")
			end
		end

		grid = DinoGrid.new({
			parent = field,
			position = UDim2.fromOffset(2, 2),
			size = UDim2.new(1, -4, 1, -4),
			targetWidth = function() return if panel.size().Y < 445 then 83 elseif compact then SETTINGS.cardWidthCompact else SETTINGS.cardWidth end,
			pad = 6,
			emptyText = "No more dinos.",
			makeCell = function(parent)
				return DinoCards.cell({
					parent = parent,
					showEquipped = false,
					single = true, -- 19.12.2026: immer der echte Dino, nie der Platzhalter
					onClick = onPickDino,
					state = function(dino)
						local elsewhere = otherPark(dino.uid) ~= nil
						return {
							selected = table.find(display, dino.uid) ~= nil,
							dimmed = dino.inTrade == true or dino.vault ~= nil or elsewhere,
							dimIcon = if elsewhere and not dino.inTrade then "park" else nil,
						}
					end,
				})
			end,
		})

		local function sortedDinos(): { any }
			local needle = string.lower(search)
			local list = {}
			for _, dino in State.getDinos() do
				if table.find(display, dino.uid) then
					continue -- steht links im Park
				end
				if needle == "" or string.find(string.lower(DinoCards.name(dino)), needle, 1, true) then
					table.insert(list, dino)
				end
			end
			local sort = SORTS[sortIndex].id
			local away = {} -- Dinos aus anderen eigenen Parks ans Ende
			for _, dino in list do
				away[dino.uid] = otherPark(dino.uid) ~= nil
			end
			table.sort(list, function(a, b)
				if away[a.uid] ~= away[b.uid] then
					return away[b.uid]
				end
				local va, vb = variantRank(a), variantRank(b)
				if sort == "variant" and va ~= vb then
					return va > vb
				end
				if sort == "level" and (a.level or 1) ~= (b.level or 1) then
					return (a.level or 1) > (b.level or 1)
				end
				if (a.rarityOrder or 0) ~= (b.rarityOrder or 0) then
					return (a.rarityOrder or 0) > (b.rarityOrder or 0)
				end
				if va ~= vb then
					return va > vb
				end
				if (a.level or 1) ~= (b.level or 1) then
					return (a.level or 1) > (b.level or 1)
				end
				return tostring(a.uid) < tostring(b.uid)
			end)
			return list
		end

		--- Die "coolsten" Dinos: Seltenheit, dann Variante, dann Level; nichts im Handel.
		--- 21.12.2026: Ausstellungsstücke bleiben immer.
		function t.best()
			local list = {}
			local picks = {}
			for _, uid in display do
				if isExhibit(uid) then
					table.insert(picks, uid)
				end
			end
			for _, dino in State.getDinos() do
				if not dino.inTrade and dino.vault == nil and otherPark(dino.uid) == nil then
					table.insert(list, dino)
				end
			end
			if #list == 0 then
				Kit.toast("You have no dinos to display yet.", "warning")
				return
			end
			table.sort(list, function(a, b)
				if (a.rarityOrder or 0) ~= (b.rarityOrder or 0) then
					return (a.rarityOrder or 0) > (b.rarityOrder or 0)
				end
				local va, vb = variantRank(a), variantRank(b)
				if va ~= vb then
					return va > vb -- 19.12.2026: Galaxy vor Neon vor Shadow ...
				end
				if (a.level or 1) ~= (b.level or 1) then
					return (a.level or 1) > (b.level or 1)
				end
				return tostring(a.uid) < tostring(b.uid)
			end)
			for _, dino in list do
				if #picks >= cap() then
					break
				end
				table.insert(picks, dino.uid)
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
			local gap = SETTINGS.slotGap
			footerScale.Scale = math.min(1,(size.X-24)/(SETTINGS.bestWidth+SETTINGS.clearWidth+SETTINGS.parksWidth+2*NewTheme.spacing.m))
			local leftW = math.floor(math.clamp(bodyW * 0.34, 160, 320))
			local top = 36
			-- zwei Karten nebeneinander, mindestens eine ganze Reihe sichtbar
			local w = math.floor((leftW - 22 - gap) / 2) -- Rand für den Auswahl-Rahmen
			w = math.max(44, math.min(w, math.floor((bodyH - top - 14) / DinoCards.ASPECT)))
			if compact then
				-- 19.12.2026 (Wunsch des Nutzers: übersichtlicher am Handy): zwei ganze Reihen sichtbar, linke Spalte schmaler
				w = math.max(64, math.min(w, math.floor((bodyH - top - 14 - gap) / 2 / DinoCards.ASPECT)))
				leftW = math.max(160, 2 * w + gap + 30)
			end
			local h = math.floor(w * DinoCards.ASPECT)
			leftBox.Position = UDim2.fromOffset(0, 0)
			leftBox.Size = UDim2.new(0, leftW, 1, 0)
			rightBox.Position = UDim2.fromOffset(leftW + 10, 0)
			rightBox.Size = UDim2.new(1, -(leftW + 10), 1, 0)
			strip.Position = UDim2.fromOffset(4, top)
			strip.Size = UDim2.new(1, -8, 1, -(top + 4))
			local startX = math.floor((leftW - 8 - (2 * w + gap)) / 2)
			local open = math.max(cap(), #display) -- nach einem Rebirth stehen evtl. mehr Dinos im Park als Plätze offen sind
			for i, sw in slotWidgets do
				sw.frame.Visible = i <= open
				sw.frame.Position = UDim2.fromOffset(startX + ((i - 1) % 2) * (w + gap), 4 + math.floor((i - 1) / 2) * (h + gap))
				sw.frame.Size = UDim2.fromOffset(w, h)
				sw.cell.setWidth(w)
				sw.plus.TextSize = math.floor(h * .35)
				sw.removeScale.Scale = if w < 70 then .72 else .90
				local badge = if w < 70 then 16 else 21
				sw.badge.Size = UDim2.fromOffset(badge, badge)
				sw.badge.Position = UDim2.fromOffset(badge / 2 + 2, badge / 2 + 2)
				sw.badge.TextSize = badge - 5
				portrait(sw)
			end
			local y = 8 + math.ceil(open / 2) * (h + gap)
			lockLabel.Visible = open < SLOTS
			lockLabel.Position = UDim2.fromOffset(6, y)
			lockLabel.Size = UDim2.new(1, -12, 0, 48)
			strip.CanvasSize = UDim2.fromOffset(0, y + (if lockLabel.Visible then 52 else 0))
			local rightW = bodyW - leftW - 10
			local sortWidth = math.floor(math.clamp(rightW * 0.28, 92, 150))
			local searchWidth = math.floor(math.clamp(rightW * 0.34, 90, 220))
			hint.Size = UDim2.new(1, -searchWidth - sortWidth - 32, 0, searchH)
			sortButton.button.Size = UDim2.fromOffset(sortWidth, searchH)
			sortButton.button.AnchorPoint = Vector2.new(0, 0)
			sortButton.button.Position = UDim2.new(1, -searchWidth - sortWidth - 12, 0, 6)
			local searchBox = rightBox:FindFirstChild("Search")
			if searchBox and searchBox:IsA("GuiObject") then
				searchBox.Size = UDim2.fromOffset(searchWidth, searchH)
				searchBox.Position = UDim2.new(1, -searchWidth - 6, 0, 6)
			end
		end
		panel.onResize(function()
			layoutStrip()
		end)

		local lastSignature = ""
		function t.render()
			for index, w in slotWidgets do
				local uid = display[index]
				local dino = if uid then lookup(uid) else nil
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
				w.badge.Text = if isExhibit(uid) then "📌" else tostring(index)
			end
			stripLabel.Text = if activeSlot then `Replace slot {activeSlot}` else `In the park {#display}/{cap()}`
			panel.setInfo(`{#display}/{cap()}`)
			if activeSlot then
				hint.Text = `Tap a dino for slot {activeSlot}`
				hint.TextColor3 = NewTheme.colors.accent
			else
				hint.Text = "Tap to display"
				hint.TextColor3 = NewTheme.colors.white
			end
			local signature = cap() .. "|" .. table.concat(display, ",")
			if signature ~= lastSignature then
				lastSignature = signature
				layoutStrip()
				t.refreshGrid(true)
			end
			grid.refreshStates()
		end

		function t.refreshGrid(keepScroll: boolean?)
			grid.setItems(sortedDinos(), keepScroll)
		end

		function t.open()
			terminalTheme = if controller then controller.getMyTheme() else "dino"
			panel.setTitle(if terminalTheme == "dino" then "My Park" else `My {ParkThemes.themes[terminalTheme].name}`)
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
			Kit.toast("The park is not ready yet.", "warning")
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
		parent = actions, name = "Refresh", text = "Reload", color = "amber",
		size = Vector2.new(136,44), textSize = 18, position = UDim2.fromOffset(0,1),
		onClick = function() handle.refresh(false) end,
	})
	returnButton = NewKit.button({
		parent = actions, name = "Return", text = "To the lobby", color = "info",
		size = Vector2.new(136,44), textSize = 18, anchor = Vector2.new(1,0),position = UDim2.new(1,-3,0,1),
		onClick = function()
			if controller then pcall(controller.returnToLobby) end
		end,
	})
	returnButton.setEnabled(false)
	listFrame = NewKit.new("ScrollingFrame",{
		Name = "Parks",Position = UDim2.fromOffset(0,listTop()),Size = UDim2.new(1,0,1,-listTop()),
		ScrollBarThickness = 5,AutomaticCanvasSize = Enum.AutomaticSize.Y,
		list = {dir = "V",gap = 12}, pad = {l=6,r=12,t=6,b=8},
	},content)
	-- 21.12.2026: Wahl der Park-Art
	local tabBar = NewKit.new("Frame",{Name = "Themes",Position = UDim2.fromOffset(4,54),Size = UDim2.new(1,-10,0,tabHeight()),BackgroundTransparency = 1},content)
	local tabs = {}
	local visible = {}
	for _, id in ParkThemes.order do
		if ParkThemes.isVisible(id) then
			table.insert(visible,id)
		end
	end
	for i, id in visible do
		local theme = ParkThemes.themes[id]
		local count = #visible
		local tab = NewKit.new("TextButton",{
			Name = id, Text = "", AutoButtonColor = false, BackgroundColor3 = C.white, textStroke = false,
			Position = UDim2.new((i-1)/count,if i == 1 then 0 else 4,0,3), Size = UDim2.new(1/count,if i == 1 or i == count then -4 else -8,1,-6),
			corner = 11, gradient = {top = theme.color,bottom = theme.dark},
		},tabBar)
		local edge = Instance.new("UIStroke")
		edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		edge.Color, edge.Thickness, edge.Parent = C.outline, 3, tab
		local shade = NewKit.new("Frame",{Name = "Shade",Size = UDim2.fromScale(1,1),BackgroundColor3 = C.outline,BackgroundTransparency = .45,corner = 11},tab)
		local label = NewKit.text({Name = "Label",text = theme.name,font = "title",size = 21,Position = UDim2.fromOffset(6,0),Size = UDim2.new(1,-12,1,0),TextScaled = true,TextWrapped = false,ZIndex = 3},tab)
		NewKit.new("UITextSizeConstraint",{MaxTextSize = 21,MinTextSize = 8},label)
		NewKit.fx.interactive(tab,tab,nil)
		tab.Activated:Connect(function()
			NewKit.sound("click")
			if not ParkThemes.isOpen(id,localPlayer) then
				Kit.toast(`{theme.name}: {theme.lockedText}.`,"warning")
				return
			end
			if chosen ~= id then
				chosen = id
				renderList()
			end
		end)
		tabs[id] = {edge = edge,shade = shade,label = label}
	end
	renderTabs = function()
		for id, tab in tabs do
			local open = ParkThemes.isOpen(id,localPlayer)
			local on = id == chosen
			tab.edge.Color = if on then C.white else C.outline
			tab.shade.Visible = not on
			tab.shade.BackgroundTransparency = if open then .6 else .3
			tab.label.Text = (if open then "" else "🔒 ") .. ParkThemes.themes[id].name
		end
	end
	renderTabs()
	statusLabel = NewKit.text({
		Name = "Status", AnchorPoint = Vector2.new(.5,.5),Position = UDim2.fromScale(.5,.6),
		Size = UDim2.new(.9,0,0,60),text = "",color = C.textDim,size = 21,TextWrapped = true,Visible = false,
	},content)
	local actionScale = NewKit.new("UIScale",{},actions)
	local previousNarrow
	local function layoutList()
		fitListHeight()
		tabBar.Size = UDim2.new(1,-10,0,tabHeight())
		listFrame.Position = UDim2.fromOffset(0,listTop())
		listFrame.Size = UDim2.new(1,0,1,-listTop())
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
		-- Park-Art: wo man steht, in der Drachenwelt der Drachen-Park, sonst der Dino-Park
		local here = if controller then controller.getLocationTheme() else nil
		chosen = here or (if type(localPlayer:GetAttribute("InDrachenwelt")) == "string" and ParkThemes.isOpen("dragon",localPlayer) then "dragon" else "dino")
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
