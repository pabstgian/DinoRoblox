--!nonstrict
--[[
	MenuController/FrameBag – "Card Frames" im Inventar (21.12.2026, Wunsch des Nutzers).

	Zeigt die Premium-Kartenrahmen (Config/ShopPacks.frameOrder, Aussehen UIStyle/Kit/CardFrame) auf einem eigenen Dino.
	Eigene Rahmen kann man anlegen oder ablegen ("No frame"), fehlende zeigen, aus welchem Paket sie kommen.
	Daten: Monetization-Status frames und frameChoice. Wählen: Remote Monetization.SetCardFrame(id | "None"),
	der Server prüft den Besitz und setzt das Spieler-Attribut "CardFrame" (alle Karten frischen sich selbst auf).

		FrameBag.open(ctx)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Client = script.Parent.Parent.Parent
local UIStyle = Client:WaitForChild("UIStyle")
local Kit = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Parts = require(UIStyle:WaitForChild("Screens"):WaitForChild("Store"):WaitForChild("Parts") :: ModuleScript)
local DinoCards = require(UIStyle:WaitForChild("Screens"):WaitForChild("Inventar"):WaitForChild("DinoCards") :: ModuleScript)
local Packs = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ShopPacks") :: ModuleScript)
local Monetization = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Monetization") :: ModuleScript) :: any
local Christmas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Christmas") :: ModuleScript) :: any
local Theme = Kit.Theme

local SETTINGS = {
	size = Vector2.new(620, 400),
	sizeCompact = Vector2.new(540, 320),
	tile = 146, -- Breite einer Kachel
	tileCompact = 122,
	cardScale = 1,
	cardScaleCompact = 0.8,
	buttonHeight = 40,
	buttonHeightCompact = 34,
}

local FrameBag = {}
local current = nil
local listening = false

--- Paket, in dem ein Rahmen steckt.
local function packOf(frameId: string)
	for _, pack in Packs.byId do
		for _, c in pack.contents do
			if c.kind == "frame" and c.frame == frameId then
				return pack
			end
		end
	end
	return nil
end

--- Karten-Item für die Vorschau: der erste eigene Dino, sonst ein T-Rex.
local function sampleItem(ctx)
	local best = nil
	for _, dino in ctx.State.getDinos() or {} do
		if best == nil or (dino.inTeam == true and best.inTeam ~= true) then
			best = dino
		end
	end
	if best then
		return DinoCards.toItem(best, true, false)
	end
	return { dinoId = "TyrannosaurusRex", name = "T-Rex", rarity = "Legendary", level = 1 }
end

local function render(sheet, ctx)
	local list = sheet.list
	Kit.clear(list)
	local compact = Kit.isCompact()
	local status = ctx.State.get("monetization")
	if type(status) ~= "table" then
		Parts.line(list, "Loading frames …", 1)
		return
	end
	local owned = {}
	for _, id in status.frames or {} do
		owned[id] = true
	end
	local tileW = if compact then SETTINGS.tileCompact else SETTINGS.tile
	local cardScale = if compact then SETTINGS.cardScaleCompact else SETTINGS.cardScale
	local buttonH = if compact then SETTINGS.buttonHeightCompact else SETTINGS.buttonHeight
	local cardH = math.floor(Theme.sizes.cardHeight * cardScale)
	Parts.line(list, "Your frame shows on all your dino cards. Other players see it when you trade.", 1, {
		color = Color3.fromRGB(220, 230, 210),
		size = if compact then 14 else 16,
	})
	local row = Kit.new("Frame", {
		Name = "Frames",
		LayoutOrder = 2,
		Size = UDim2.new(1, -4, 0, cardH + 62 + buttonH),
		AutomaticSize = Enum.AutomaticSize.Y,
		list = { dir = "H", gap = 2, ha = "Center", va = "Top" },
	}, list)
	local rowLayout = row:FindFirstChildOfClass("UIListLayout")
	if rowLayout then
		rowLayout.Wraps = true -- ab fünf Rahmen eine zweite Reihe
	end

	local item = sampleItem(ctx)
	local function tile(order: number, id: string, title: string)
		local pack = packOf(id)
		local has = id == "None" or owned[id] == true
		local active = has and (status.frameChoice or "None") == id
		local holder = Kit.new("Frame", { Name = id, LayoutOrder = order, Size = UDim2.fromOffset(tileW, cardH + 62 + buttonH) }, row)
		local cardHolder = Kit.new("Frame", {
			Name = "CardHolder",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 16),
			Size = UDim2.fromOffset(Theme.sizes.cardWidth, Theme.sizes.cardHeight),
		}, holder)
		local fit = Instance.new("UIScale")
		fit.Scale = cardScale
		fit.Parent = cardHolder
		local shown = table.clone(item)
		shown.frame = if id == "None" then false else id
		local busy = false
		local function choose()
			if not has and id == "Christmas" then -- Weihnachts-Shop (für Geschenke)
				sheet.close()
				if ctx.open then
					ctx.open("Christmas")
				end
				return
			end
			if not has then
				ctx.Kit.toast(`Get this frame in the {if pack then pack.title else "shop"}!`, "info")
				return
			end
			if busy or active then
				return
			end
			busy = true
			local ok, res = ctx.Remotes.invoke("Monetization", "SetCardFrame", id)
			busy = false
			local success = ok and type(res) == "table" and res.ok == true
			ctx.Kit.toast(
				(if type(res) == "table" then res.message else nil) or (if success then "Card frame changed!" else "That didn't work."),
				if success then "success" else "error"
			)
			if success then
				status.frameChoice = if id == "None" then nil else id
				if sheet.isOpen() then
					render(sheet, ctx)
				end
			end
		end
		Kit.card({ parent = cardHolder, item = shown, onClick = choose })
		Kit.text({
			Name = "Title",
			text = title,
			font = "title",
			size = if compact then 15 else 18,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, cardH + 26),
			Size = UDim2.new(1, -6, 0, 24),
			TextScaled = true,
		}, holder)
		local button = Kit.button({
			name = "Use",
			text = if active then "In use" elseif has then "Use" elseif id == "Christmas" then "Christmas Shop" elseif pack then pack.title else "Shop",
			color = if active then "inactive" elseif has then "confirm" else "amber",
			size = Vector2.new(tileW - 14, buttonH),
			anchor = Vector2.new(0.5, 0),
			position = UDim2.new(0.5, 0, 0, cardH + 54),
			textSize = if has then nil else (if compact then 13 else 15),
			parent = holder,
			onClick = choose,
		})
		local label = button.label
		if not has and label then
			label.AutomaticSize = Enum.AutomaticSize.None
			label.Size = UDim2.new(1, -10, 1, -8)
			label.TextScaled = true
		end
	end
	tile(1, "None", "No frame")
	local order = 1
	for _, id in Packs.frameOrder do
		-- Rahmen aus Paketen, die es noch nicht zu kaufen gibt, erst zeigen, wenn man sie besitzt
		-- (Weihnachten: ohne Besitz nur während des Events)
		if owned[id] or ((id ~= "Skelett" or Monetization.isConfigured(Monetization.productByKey.SkeletonPack)) and (id ~= "Christmas" or Christmas.isActive())) then
			order += 1
			tile(order, id, Packs.frameNames[id] or id)
		end
	end
end

function FrameBag.open(ctx)
	if current and current.isOpen() then
		render(current, ctx)
		return current
	end
	local compact = Kit.isCompact()
	local sheet
	sheet = Parts.sheet({
		name = "FrameBag",
		title = "Card Frames",
		icon = "cardFrames",
		family = "collect",
		size = if compact then SETTINGS.sizeCompact else SETTINGS.size,
		onClose = function()
			if current == sheet then
				current = nil
			end
		end,
	})
	current = sheet
	render(sheet, ctx)
	if not listening then
		listening = true
		-- nur neu bauen, wenn sich Besitz oder Wahl geändert haben (der Status kommt oft)
		local last = nil
		ctx.State.on("monetization", function(status)
			local key = if type(status) == "table"
				then table.concat(status.frames or {}, ",") .. "|" .. tostring(status.frameChoice)
				else ""
			local changed = key ~= last
			last = key
			if changed and current and current.isOpen() then
				render(current, ctx)
			end
		end)
	end
	task.spawn(ctx.State.refreshMonetization)
	return sheet
end

return FrameBag
