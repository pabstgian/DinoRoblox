--!nonstrict
--[[
	Windows/Park.luau – Park-Fenster (Agent 28).

	Zwei Teile:
	  1. Park-Liste (öffnet die Parkzone in der Lobby): alle Parks im Server mit Park-Wert und Anzahl Dinos,
	     "Besuchen", "Mein Park", "Zurück zur Lobby". Daten: ParkController.getParkList().
	  2. Platz-Auswahl "Dino ausstellen" (öffnet sich, wenn der Spieler am eigenen Sockel E drückt oder tippt):
	     ParkController.SlotSelected(slotKey, uid?) -> Dino wählen oder den Platz räumen.

	Der Server entscheidet alles (Besitz, Platz frei, nicht im Handel/Kampf). Antworten kommen über
	ParkController.Results und werden als Meldung gezeigt (docs/systeme/Park.md).

	Öffnen: ctx.open("Park")                              -- Liste
	        ctx.open("Park", { slot = "p3", uid = uid? })  -- Platz-Auswahl (aus dem Controller-Signal)
]]

local Players = game:GetService("Players")

-- Offene Werte (Standard, leicht änderbar)
local SETTINGS = {
	rowHeight = 52,
	--- Mindestabstand zwischen zwei Listenabfragen (der Server begrenzt auf 1/s).
	refreshGap = 2,
	pickerWidth = 780,
	pickerHeight = 600,
	searchDebounce = 0.25,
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

	local pickerWindow = nil
	local pickerGrid = nil
	local pickerSlot: string? = nil
	local pickerUid: string? = nil
	local pickerTitleLabel = nil
	local pickerRemove = nil
	local pickerSearch = ""

	local win = Kit.window({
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
				return "Du bist in deinem Park.", true
			end
			return `Du besuchst den Park von {ownerName or "?"}.`, true
		end
		return "Du bist in der Lobby.", false
	end

	local function updateLocation()
		if locationLabel == nil then
			return
		end
		local text, inPark = locationText()
		locationLabel.Text = text
		Kit.setButton(returnButton, { enabled = inPark })
	end

	local closePicker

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
					if type(message) == "string" and message ~= "" then
						Kit.toast(message, if ok then "success" else "warning")
					end
					if ok then
						if action == "Visit" or action == "Return" then
							win.close()
						elseif action == "Place" or action == "Remove" then
							closePicker()
						end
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
	local function addParkRow(parent, entry, index: number)
		local isSelf = entry.isSelf == true or (localPlayer ~= nil and entry.userId == localPlayer.UserId)
		local row = Kit.new("Frame", {
			Name = "Park_" .. tostring(entry.userId),
			Size = UDim2.new(1, 0, 0, SETTINGS.rowHeight),
			LayoutOrder = index,
			BackgroundColor3 = if isSelf then Theme.colors.accentDark else Theme.colors.panel,
			BackgroundTransparency = if isSelf then 0.3 else 0.1,
			corner = Theme.corner.s + 2,
			stroke = if isSelf then { color = Theme.colors.accent, thickness = 1.5 } else nil,
		}, parent)
		Kit.new("TextLabel", {
			Name = "Rank",
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.fromOffset(46, SETTINGS.rowHeight),
			Text = "#" .. tostring(index),
			Font = Theme.font.bold,
			TextColor3 = if index == 1 then Theme.colors.currency else Theme.colors.textDim,
		}, row)
		Kit.new("TextLabel", {
			Name = "Name",
			Position = UDim2.fromOffset(58, 6),
			Size = UDim2.new(1, if compact then -250 else -320, 0, 22),
			Text = if isSelf then `{entry.name or "?"} (du)` else tostring(entry.name or "?"),
			Font = Theme.font.bold,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
		Kit.new("TextLabel", {
			Name = "Info",
			Position = UDim2.fromOffset(58, 28),
			Size = UDim2.new(1, if compact then -250 else -320, 0, 18),
			Text = `{Kit.fmt.int(entry.dinoCount or 0)} Dinos  |  Park-Wert {Kit.fmt.int(entry.parkScore or 0)}`,
			TextSize = Theme.textSize.small,
			TextColor3 = Theme.colors.textDim,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, row)
		Kit.button({
			parent = row,
			text = if isSelf then "Mein Park" else "Besuchen",
			style = if isSelf then "primary" else "info",
			width = if compact then 120 else 140,
			height = 38,
			anchor = Vector2.new(1, 0.5),
			position = UDim2.new(1, -8, 0.5, 0),
			onClick = function()
				if controller then
					pcall(controller.visit, entry.userId)
				end
			end,
		})
	end

	local function renderList()
		if listFrame == nil then
			return
		end
		Kit.clear(listFrame)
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
	-- Platz-Auswahl
	---------------------------------------------------------------------------
	local function slotNumber(slotKey: string?): string
		local digits = if slotKey then string.match(slotKey, "%d+") else nil
		return digits or "?"
	end

	local function pickerItems(): { any }
		local result = {}
		local needle = string.lower(pickerSearch)
		for _, dino in State.getDinos() do
			local ok = true
			if needle ~= "" then
				local name = string.lower(dino.name or Kit.dinoName(dino.dinoId or ""))
				ok = string.find(name, needle, 1, true) ~= nil
			end
			if ok then
				table.insert(result, dino)
			end
		end
		Util.sortStable(result, function(a, b)
			if (a.rarityOrder or 0) ~= (b.rarityOrder or 0) then
				return (a.rarityOrder or 0) > (b.rarityOrder or 0)
			end
			return (a.level or 1) > (b.level or 1)
		end)
		return result
	end

	local function renderPicker()
		if pickerWindow == nil then
			return
		end
		local slot = pickerSlot
		pickerTitleLabel.Text = `Platz {slotNumber(slot)}`
		local occupied = pickerUid ~= nil
		local dino = if pickerUid then State.getDino(pickerUid) else nil
		if occupied then
			local name = if dino then (dino.name or Kit.dinoName(dino.dinoId or "")) else "ein Dino"
			pickerTitleLabel.Text = `Platz {slotNumber(slot)}: {name} steht hier`
		end
		Kit.setButton(pickerRemove, { enabled = occupied })
		pickerRemove.Visible = occupied
		pickerGrid.setItems(pickerItems(), true)
	end

	closePicker = function()
		if pickerWindow then
			pickerWindow.close()
		end
	end

	local function ensurePicker()
		if pickerWindow ~= nil then
			return
		end
		pickerWindow = Kit.window({
			title = "Dino ausstellen",
			name = "ParkPicker",
			layer = "overlay",
			width = SETTINGS.pickerWidth,
			height = SETTINGS.pickerHeight,
			onOpen = function()
				task.spawn(State.refreshInventory)
			end,
		})
		local content = pickerWindow.content
		local bar = Kit.new("Frame", {
			Name = "Bar",
			Size = UDim2.new(1, 0, 0, 44),
			list = { dir = "H", gap = 8, va = "Center" },
		}, content)
		pickerTitleLabel = Kit.new("TextLabel", {
			Name = "SlotTitle",
			Size = UDim2.new(1, -150, 1, 0),
			LayoutOrder = 1,
			Text = "",
			TextSize = Theme.textSize.large,
			Font = Theme.font.bold,
			TextTruncate = Enum.TextTruncate.AtEnd,
		}, bar)
		pickerRemove = Kit.button({
			parent = bar,
			text = "Platz räumen",
			style = "danger",
			width = 140,
			height = 40,
			layoutOrder = 2,
			onClick = function()
				if pickerSlot and controller then
					pcall(controller.remove, pickerSlot)
				end
			end,
		})
		local searchRow = Kit.new("Frame", {
			Name = "SearchRow",
			Position = UDim2.fromOffset(0, 50),
			Size = UDim2.new(1, 0, 0, 36),
		}, content)
		Kit.textBox({
			parent = searchRow,
			placeholder = "Suchen ...",
			size = UDim2.fromOffset(if compact then 180 else 240, 36),
			maxLength = 30,
			onChanged = function(text)
				pickerSearch = text
				task.delay(SETTINGS.searchDebounce, function()
					if pickerSearch == text and pickerWindow.isOpen() then
						pickerGrid.setItems(pickerItems())
					end
				end)
			end,
		})
		Kit.label({
			parent = searchRow,
			text = "Tippe einen Dino an, um ihn hier auszustellen.",
			textSize = Theme.textSize.small + 1,
			color = Theme.colors.textDim,
			size = UDim2.new(1, -(if compact then 190 else 250), 1, 0),
			position = UDim2.new(0, if compact then 190 else 250, 0, 0),
			truncate = true,
		})
		pickerGrid = CardGrid.new(ctx, {
			parent = content,
			position = UDim2.fromOffset(0, 94),
			size = UDim2.new(1, 0, 1, -94),
			small = compact,
			emptyText = "Keine Dinos gefunden.",
			isDimmed = function(dino)
				return dino.inTrade == true
			end,
			onClick = function(dino)
				if dino.inTrade then
					Kit.toast("Dieser Dino liegt in einem Handel.", "warning")
					return
				end
				if pickerSlot and controller then
					pcall(controller.place, dino.uid, pickerSlot)
				end
			end,
		})
		State.on("inventory", function()
			if pickerWindow.isOpen() then
				pickerGrid.setItems(pickerItems(), true)
			end
		end)
	end

	local function openPicker(slotKey: string, uid: string?)
		if not ensureController() then
			Kit.toast("Der Park ist noch nicht bereit.", "warning")
			return
		end
		ensurePicker()
		pickerSlot = slotKey
		pickerUid = uid
		pickerSearch = ""
		pickerWindow.open()
		renderPicker()
	end

	---------------------------------------------------------------------------
	-- Aufbau der Liste
	---------------------------------------------------------------------------
	local content = win.content
	local bar = Kit.new("Frame", {
		Name = "Bar",
		Size = UDim2.new(1, 0, 0, 44),
		list = { dir = "H", gap = 8, va = "Center" },
	}, content)
	locationLabel = Kit.new("TextLabel", {
		Name = "Location",
		Size = UDim2.new(1, -(if compact then 304 else 334), 1, 0),
		LayoutOrder = 1,
		Text = "",
		Font = Theme.font.bold,
		TextColor3 = Theme.colors.textDim,
		TextTruncate = Enum.TextTruncate.AtEnd,
	}, bar)
	refreshButton = Kit.button({
		parent = bar,
		text = "Aktualisieren",
		width = if compact then 130 else 140,
		height = 40,
		layoutOrder = 2,
		onClick = function()
			handle.refresh(false)
		end,
	})
	returnButton = Kit.button({
		parent = bar,
		text = "Zurück zur Lobby",
		style = "ghost",
		width = if compact then 150 else 170,
		height = 40,
		layoutOrder = 3,
		enabled = false,
		onClick = function()
			if controller then
				pcall(controller.returnToLobby)
			end
		end,
	})
	listFrame = Kit.scrollList({
		parent = content,
		position = UDim2.fromOffset(0, 52),
		size = UDim2.new(1, 0, 1, -52),
		gap = 6,
		pad = { r = 6, b = 4 },
	})
	statusLabel = Kit.new("TextLabel", {
		Name = "Status",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.55),
		Size = UDim2.new(0.8, 0, 0, 60),
		Text = "",
		TextColor3 = Theme.colors.textDim,
		TextSize = Theme.textSize.large,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Center,
		Visible = false,
	}, content)

	handle.open = function(args)
		ensureController()
		if args and type(args.slot) == "string" then
			openPicker(args.slot, if type(args.uid) == "string" then args.uid else nil)
			return
		end
		win.open()
		updateLocation()
		handle.refresh(true)
	end
	handle.close = function()
		win.close()
		closePicker()
	end
	handle.isOpen = function()
		return win.isOpen() or (pickerWindow ~= nil and pickerWindow.isOpen())
	end
	return handle
end
