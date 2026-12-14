--!nonstrict
--[[
	Windows/SeasonPass.luau – Saison-Pass (Agent 28; Neubau Phase 2 Agent STORE, 09.12.2026).

	Zeigt Saison (mit Restzeit), Stufe, Pass-XP, alle Stufen mit Gratis- und Premium-Belohnung. Belohnungen holt man
	pro Stufe ab oder alle auf einmal. Premium kaufen läuft über den Kauf-Ablauf des Shops (MenuController/Purchase.luau,
	ein Klick; Chancen über den "%"-Knopf).

	Neubau Phase 2: Tafel im neuen Stil (UIStyle/Kit.panel, Familie "economy", Icon schräg über dem Rand). Oben ein
	dunkles Feld mit Saison, Stufe, Restzeit, XP-Balken, rechts der violette Robux-Knopf "Premium" (oder "Premium aktiv")
	und der grüne Knopf "Alle abholen" mit rotem Zähler. Darunter waagrecht scrollbar je Stufe eine Spalte mit Gratis-
	und Premium-Feld (Premium mit Goldrand); erreichte Stufen tragen einen grünen Knopf "Abholen".

	Remotes: SeasonPass.GetState/ClaimTier/ClaimAll/State, Monetization.RequestPurchase("SeasonPassPremium")
	         (docs/systeme/Monetization.md). Der Server prüft alles (erreicht, Premium, schon abgeholt).
	Öffnen: ctx.open("SeasonPass")
]]

local Client = script.Parent.Parent.Parent.Parent
local UIStyle = Client:WaitForChild("UIStyle")
local UI = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Parts = require(UIStyle:WaitForChild("Screens"):WaitForChild("Store"):WaitForChild("Parts") :: ModuleScript)
local Style = UI.Theme

local SETTINGS = {
	windowWidth = 780, -- 11.12.2026: gleich gross wie der Shop (Wunsch des Nutzers)
	windowHeight = 500,
	columnWidth = 124,
	columnWidthCompact = 104,
	columnGap = 10,
	headerHeight = 112,
	headerHeightCompact = 78,
	premiumKey = "SeasonPassPremium",
	--- Beim Öffnen so weit links vom aktuellen Level scrollen (virtuelle Pixel).
	scrollLead = 130,
	tickSeconds = 1,
}

--- Belohnungs-Art -> Icon (Config/UiIcons) und Textfarbe (Theme.colors-Schlüssel).
local REWARD_LOOKS = {
	Currency = { icon = "currency", color = "fossils" },
	LuckPotion = { icon = "potion", color = "luck" },
	Pack = { icon = "🥚", color = "accent" },
	Trophy = { icon = "trophy", color = "level" },
	InventorySlots = { icon = "inventory", color = "text" },
}

return function(ctx)
	local Kit = ctx.Kit -- alter Kit: Formatierung (Kit.fmt) und Meldungen (Kit.toast, DisplayOrder 100)
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util

	local tickToken = 0
	local claiming = false
	local endLabel: TextLabel? = nil
	local handle = {}

	local panel = UI.panel({
		name = "SeasonPass",
		title = "Saison-Pass",
		icon = "season",
		family = "economy",
		size = Vector2.new(SETTINGS.windowWidth, SETTINGS.windowHeight),
		onClose = function()
			tickToken += 1
		end,
	})
	local headerFrame: Frame = UI.new("Frame", {
		Name = "SeasonHeader",
		BackgroundColor3 = Style.colors.field,
		BackgroundTransparency = 0.1,
		ZIndex = 4,
		corner = Style.corner.field,
		stroke = { color = Style.colors.fieldStroke, thickness = Style.stroke.field },
	}, panel.body)
	local scroll: ScrollingFrame = UI.new("ScrollingFrame", {
		Name = "Tiers",
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		HorizontalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		ScrollBarThickness = 8,
		ZIndex = 4,
		list = { dir = "H", gap = SETTINGS.columnGap, va = "Top" },
		pad = { l = 4, r = 4, t = 4, b = 4 },
	}, panel.body)

	local function compact(): boolean
		return panel.compact()
	end

	local function layout()
		local h = if compact() then SETTINGS.headerHeightCompact else SETTINGS.headerHeight
		headerFrame.Size = UDim2.new(1, 0, 0, h)
		scroll.Position = UDim2.fromOffset(0, h + 8)
		scroll.Size = UDim2.new(1, 0, 1, -(h + 8))
	end

	local function premiumOffer()
		local season = State.get("season")
		local offer = { key = SETTINGS.premiumKey, showsOdds = true }
		local status = State.get("monetization")
		if status then
			for _, product in status.products or {} do
				if product.key == SETTINGS.premiumKey then
					offer = table.clone(product)
					break
				end
			end
		end
		if season and season.premiumOffer then
			offer.priceRobux = offer.priceRobux or season.premiumOffer.priceRobux
			offer.displayName = offer.displayName or season.premiumOffer.displayName
			if season.premiumOffer.available == false then
				offer.available = false
			end
		end
		return offer
	end

	--- 13.12.2026: Belohnungs-Fenster im neuen Stil (UI.reward). false = nicht gezeigt (dann Meldung).
	local function showRewards(texts: { string }): boolean
		if #texts == 0 or type(UI.reward) ~= "function" then
			return false
		end
		return (pcall(UI.reward, { title = "SAISON-PASS!", icon = "season", texts = texts }))
	end

	local function claim(track: string, tier: number)
		if claiming then
			return
		end
		claiming = true
		task.spawn(function()
			local ok, response = Remotes.invoke("SeasonPass", "ClaimTier", track, tier)
			claiming = false
			if ok and type(response) == "table" and (response.ok == true or response.code == "ok") then
				local reward = response.reward
				local text = if type(reward) == "table" and reward.text then reward.text else "Belohnung abgeholt."
				if not showRewards({ text }) then
					Kit.toast(`Abgeholt: {text}`, "success")
				end
			else
				Kit.toast(Util.messageOf(response, "Die Belohnung kann gerade nicht abgeholt werden."), "warning")
			end
			State.refreshSeason()
		end)
	end

	local function claimAll()
		if claiming then
			return
		end
		claiming = true
		task.spawn(function()
			local ok, response = Remotes.invoke("SeasonPass", "ClaimAll")
			claiming = false
			if ok and type(response) == "table" then
				local count = if type(response.claimed) == "table" then #response.claimed else 0
				local texts: { string } = {}
				for _, entry in (if count > 0 then response.claimed else {}) do
					local reward = if type(entry) == "table" then entry.reward else nil
					if type(reward) == "table" and type(reward.text) == "string" then
						table.insert(texts, reward.text)
					end
				end
				if count > 0 and showRewards(texts) then
					-- Fenster zeigt die Belohnungen
				elseif count > 0 then
					Kit.toast(`{count} Belohnungen abgeholt.`, "success")
				else
					Kit.toast("Es gibt nichts zum Abholen.", "info")
				end
			else
				Kit.toast("Abholen ist gerade nicht möglich.", "warning")
			end
			State.refreshSeason()
		end)
	end

	---------------------------------------------------------------------------
	-- Rendern
	---------------------------------------------------------------------------
	local function stateText(parent: Instance, text: string, color: Color3, c: boolean)
		local label = UI.text({
			Name = "State",
			text = text,
			font = "title",
			size = if c then Style.textSize.tiny else Style.textSize.small,
			color = color,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 1, -6),
			Size = UDim2.new(1, -10, 0, if c then 16 else 22),
			TextScaled = true,
			ZIndex = 6,
		}, parent)
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = if c then Style.textSize.tiny else Style.textSize.small
		limit.MinTextSize = 8
		limit.Parent = label
	end

	local function rewardCell(parent: Instance, season, tierData, track: string): Frame
		local c = compact()
		local reward = tierData[track]
		local isPremiumTrack = track == "premium"
		local tier = tierData.tier
		local reached = tier <= (season.tier or 0)
		local claimedList = if isPremiumTrack then season.claimedPremium else season.claimedFree
		local claimed = Util.hasClaimed(claimedList, tier)
		local locked = isPremiumTrack and not season.premium
		local ready = reached and not claimed and reward ~= nil and not locked

		local cell: Frame = UI.new("Frame", {
			Name = if isPremiumTrack then "Premium" else "Free",
			BackgroundColor3 = Style.colors.white,
			BackgroundTransparency = 0,
			ZIndex = 5,
			corner = Style.corner.card,
			stroke = {
				color = if isPremiumTrack then Style.colors.level elseif ready then Style.colors.check else Style.colors.outline,
				thickness = if ready or isPremiumTrack then Style.stroke.card else Style.stroke.field,
			},
			gradient = if isPremiumTrack
				then { top = Style.shade(Style.families.economy.bottom, 0.55), bottom = Style.colors.field }
				else { top = Style.colors.panelTop, bottom = Style.colors.field },
		}, parent)
		UI.text({
			Name = "Track",
			text = if isPremiumTrack then "PREMIUM" else "GRATIS",
			font = "title",
			size = Style.textSize.tiny,
			color = if isPremiumTrack then Style.colors.level else Style.colors.textDim,
			Position = UDim2.fromOffset(0, 3),
			Size = UDim2.new(1, 0, 0, 14),
			ZIndex = 6,
		}, cell)
		if reward == nil then
			UI.text({ Name = "Empty", text = "–", color = Style.colors.textDim, Size = UDim2.fromScale(1, 1), ZIndex = 6 }, cell)
			return cell
		end
		local look = REWARD_LOOKS[reward.type] or { icon = "gift", color = "text" }
		-- Handy (kompakt): Feld nur ~64 px hoch, darum ohne Bild, nur Text (sonst verschwindet der Text)
		local iconSize = if c then 0 else 34
		if not c then
			UI.icon(look.icon, iconSize, cell, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0, 17),
				ZIndex = 6,
			})
		end
		local text = UI.text({
			Name = "Reward",
			text = reward.text or "Belohnung",
			font = "title",
			size = if c then Style.textSize.tiny else Style.textSize.small,
			color = (Style.colors :: any)[look.color] or Style.colors.text,
			Position = UDim2.fromOffset(5, 17 + iconSize),
			Size = UDim2.new(1, -10, 1, -(17 + iconSize + (if c then 28 else 40))),
			TextWrapped = true,
			TextScaled = true,
			ZIndex = 6,
		}, cell)
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = if c then Style.textSize.tiny else Style.textSize.small
		limit.MinTextSize = 8
		limit.Parent = text

		if claimed then
			stateText(cell, "✔ Abgeholt", Style.colors.check, c)
		elseif locked then
			stateText(cell, "🔒 Premium", Style.colors.textDim, c)
		elseif reached then
			UI.button({
				name = "Claim",
				text = "Abholen",
				color = "confirm",
				size = Vector2.new((if c then SETTINGS.columnWidthCompact else SETTINGS.columnWidth) - 14, if c then 26 else 36),
				anchor = Vector2.new(0.5, 1),
				position = UDim2.new(0.5, 0, 1, -4),
				parent = cell,
				zIndex = 7,
				sound = "claim",
				onClick = function()
					claim(track, tier)
				end,
			})
		else
			stateText(cell, "Noch nicht erreicht", Style.colors.textDim, c)
		end
		return cell
	end

	local function renderHeader(season)
		UI.clear(headerFrame)
		local c = compact()
		local seasonName = if season.season and season.season.displayName then season.season.displayName else "Saison"
		local leftW = UDim2.new(1, if c then -200 else -280, 0, 0)
		local title = UI.text({
			Name = "Title",
			text = `{seasonName}  ·  Stufe {season.tier or 0} / {season.tierCount or 50}`,
			font = "title",
			size = if c then Style.textSize.body + 1 else Style.textSize.large,
			align = "Left",
			Position = UDim2.fromOffset(12, if c then 4 else 8),
			Size = leftW + UDim2.fromOffset(0, if c then 22 else 30),
			TextScaled = true,
			ZIndex = 6,
		}, headerFrame)
		local titleLimit = Instance.new("UITextSizeConstraint")
		titleLimit.MaxTextSize = if c then Style.textSize.body + 1 else Style.textSize.large
		titleLimit.MinTextSize = 10
		titleLimit.Parent = title
		local needed = season.xpForNextTier or 0
		local into = season.xpIntoTier or 0
		local atMax = (season.tier or 0) >= (season.tierCount or 50)
		UI.progress({
			parent = headerFrame,
			position = UDim2.fromOffset(12, if c then 30 else 44),
			size = leftW + UDim2.fromOffset(0, if c then 20 else 26),
			color = "info",
			value = if atMax or needed <= 0 then 1 else into,
			max = if atMax or needed <= 0 then 1 else needed,
			text = if atMax then "Höchste Stufe erreicht" else `{Kit.fmt.int(into)} / {Kit.fmt.int(needed)} XP`,
		})
		local xpText = if season.xpPerWin then `   ·   {season.xpPerWin} XP pro Sieg` else ""
		endLabel = UI.text({
			Name = "Ends",
			text = xpText,
			size = if c then Style.textSize.tiny else Style.textSize.small + 1,
			color = Style.colors.textDim,
			align = "Left",
			Position = UDim2.fromOffset(12, if c then 54 else 78),
			Size = leftW + UDim2.fromOffset(0, if c then 16 else 22),
			ZIndex = 6,
		}, headerFrame)
		endLabel:SetAttribute("Suffix", xpText)

		-- rechts: Premium (Robux, violett) und Alle abholen (grün)
		local buttonW = if c then 180 else 250
		local buttonH = if c then 32 else Style.sizes.buttonHeightSmall
		local right: Frame = UI.new("Frame", {
			Name = "Actions",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -10, 0.5, 0),
			Size = UDim2.fromOffset(buttonW, buttonH * 2 + 6),
			ZIndex = 6,
			list = { dir = "V", gap = 6, ha = "Right", va = "Center" },
		}, headerFrame)
		if season.premium then
			Parts.pill({
				parent = right,
				name = "PremiumActive",
				icon = "star",
				text = "Premium aktiv",
				width = buttonW,
				height = buttonH,
				color = Style.buttons.amber,
				layoutOrder = 1,
				zIndex = 7,
			})
		else
			local offer = premiumOffer()
			local price = tonumber(offer.priceRobux)
			local premium = UI.button({
				name = "Premium",
				text = if price and price > 0 then `Premium {Parts.robux(price)}` else "Premium",
				icon = "robux",
				color = "robux",
				size = Vector2.new(buttonW, buttonH),
				parent = right,
				layoutOrder = 1,
				zIndex = 7,
				textSize = if c then Style.textSize.small else Style.textSize.body + 1,
				onClick = function()
					ctx.purchase.buy(offer)
				end,
			})
			premium.setEnabled(offer.available ~= false)
		end
		local claimable = season.claimable or {}
		local count = (claimable.free or 0) + (if season.premium then claimable.premium or 0 else 0)
		local all = UI.button({
			name = "ClaimAll",
			text = "Alle abholen",
			icon = "gift",
			color = "confirm",
			size = Vector2.new(buttonW, buttonH),
			parent = right,
			layoutOrder = 2,
			zIndex = 7,
			sound = "claim",
			textSize = if c then Style.textSize.small else Style.textSize.body + 1,
			onClick = claimAll,
		})
		all.setEnabled(count > 0)
		all.setBadge(count)
	end

	local function updateCountdown()
		local season = State.get("season")
		local label = endLabel
		if label == nil or label.Parent == nil or season == nil or season.season == nil then
			return
		end
		local remaining = Util.secondsUntil(season.season.endsAt)
		local suffix = label:GetAttribute("Suffix") or ""
		label.Text = (if remaining > 0 then `⏱ Saison endet in {Kit.fmt.longDuration(remaining)}` else "⏱ Saison endet gleich") .. suffix
	end

	local function render(scrollToCurrent: boolean?)
		local season = State.get("season")
		local oldPosition = scroll.CanvasPosition
		UI.clear(scroll)
		if season == nil then
			UI.clear(headerFrame)
			UI.text({
				Name = "Loading",
				text = "Der Saison-Pass wird geladen …",
				color = Style.colors.textDim,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 6,
			}, headerFrame)
			return
		end
		renderHeader(season)
		updateCountdown()
		local c = compact()
		local columnW = if c then SETTINGS.columnWidthCompact else SETTINGS.columnWidth
		local labelH = if c then 18 else 24
		for index, tierData in season.tiers or {} do
			local reached = tierData.tier <= (season.tier or 0)
			local current = tierData.tier == (season.tier or 0)
			local column: Frame = UI.new("Frame", {
				Name = "Tier" .. tierData.tier,
				Size = UDim2.new(0, columnW, 1, -6),
				LayoutOrder = index,
				ZIndex = 5,
			}, scroll)
			UI.text({
				Name = "Label",
				text = `Stufe {tierData.tier}`,
				font = "title",
				size = if c then Style.textSize.small else Style.textSize.body + 1,
				color = if current then Style.colors.accent elseif reached then Style.colors.level else Style.colors.textDim,
				Size = UDim2.new(1, 0, 0, labelH),
				ZIndex = 6,
			}, column)
			local free = rewardCell(column, season, tierData, "free")
			free.Position = UDim2.fromOffset(0, labelH + 2)
			free.Size = UDim2.new(1, 0, 0.5, -(labelH + 2) / 2 - 3)
			local premium = rewardCell(column, season, tierData, "premium")
			premium.AnchorPoint = Vector2.new(0, 1)
			premium.Position = UDim2.fromScale(0, 1)
			premium.Size = UDim2.new(1, 0, 0.5, -(labelH + 2) / 2 - 3)
		end
		if scrollToCurrent then
			task.defer(function()
				task.wait()
				if scroll.Parent then
					local x = math.max(0, ((season.tier or 1) - 1) * (columnW + SETTINGS.columnGap) - SETTINGS.scrollLead)
					scroll.CanvasPosition = Vector2.new(x, 0)
				end
			end)
		else
			task.defer(function()
				if scroll.Parent then
					scroll.CanvasPosition = oldPosition
				end
			end)
		end
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------
	local lastSize = panel.size()
	panel.onResize(function(size)
		if size == lastSize then
			return
		end
		lastSize = size
		layout()
		if panel.isOpen() then
			render(false)
		end
	end)
	layout()

	State.on("season", function()
		if panel.isOpen() then
			render(false)
		end
	end)
	State.on("monetization", function()
		if panel.isOpen() and State.get("season") then
			render(false)
		end
	end)

	handle.open = function()
		local wasOpen = panel.isOpen()
		panel.open()
		render(not wasOpen)
		task.spawn(function()
			State.refreshSeason()
			State.refreshMonetization()
		end)
		tickToken += 1
		local mine = tickToken
		task.spawn(function()
			while panel.isOpen() and mine == tickToken do
				updateCountdown()
				task.wait(SETTINGS.tickSeconds)
			end
		end)
	end
	handle.close = function()
		panel.close()
	end
	handle.isOpen = function()
		return panel.isOpen()
	end
	return handle
end
