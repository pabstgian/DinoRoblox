--!nonstrict
--[[
	Windows/SeasonPass.luau – Saison-Pass (Agent 28).

	Zeigt Saison (mit Restzeit), Stufe, Pass-XP, alle Stufen mit Gratis- und Premium-Belohnung. Belohnungen holt man
	pro Stufe ab oder alle auf einmal. Premium kaufen läuft über den Kauf-Ablauf des Shops (Chancen zuerst).

	Remotes: SeasonPass.GetState/ClaimTier/ClaimAll/State, Monetization.RequestPurchase("SeasonPassPremium")
	         (docs/systeme/Monetization.md). Der Server prüft alles (erreicht, Premium, schon abgeholt).
	Öffnen: ctx.open("SeasonPass")
]]

local SETTINGS = {
	columnWidth = 118,
	columnGap = 8,
	headerHeight = 104,
	headerHeightCompact = 106,
	premiumKey = "SeasonPassPremium",
	--- Beim Öffnen so weit links vom aktuellen Level scrollen (Pixel).
	scrollLead = 130,
	tickSeconds = 1,
}

local REWARD_COLORS = {
	Currency = "currency",
	LuckPotion = "luck",
	Pack = "accent",
	Trophy = "warning",
	InventorySlots = "info",
}

return function(ctx)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util

	local compact = Kit.isCompact()
	local scroll = nil
	local headerFrame = nil
	local endLabel = nil
	local tickToken = 0
	local claiming = false

	local win = Kit.window({
		title = "Saison-Pass",
		icon = "season",
		name = "SeasonPass",
		onOpen = function()
			task.spawn(function()
				State.refreshSeason()
				State.refreshMonetization()
			end)
		end,
	})
	local handle = {}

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
				Kit.toast(`Abgeholt: {text}`, "success")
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
				if count > 0 then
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
	local function rewardCell(parent, season, tierData, track: string)
		local reward = tierData[track]
		local isPremiumTrack = track == "premium"
		local tier = tierData.tier
		local reached = tier <= (season.tier or 0)
		local claimedList = if isPremiumTrack then season.claimedPremium else season.claimedFree
		local claimed = Util.hasClaimed(claimedList, tier)
		local locked = isPremiumTrack and not season.premium

		local cell = Kit.new("Frame", {
			Name = if isPremiumTrack then "Premium" else "Free",
			-- UI-Stil-Runde 08.12.2026: Premium-Reihe dunkel mit goldenem Rand (Theme statt eigener Farbe)
			BackgroundColor3 = if isPremiumTrack then Theme.colors.panelDark else Theme.colors.panel,
			BackgroundTransparency = 0,
			corner = Theme.corner.s + 2,
			stroke = {
				color = if isPremiumTrack then Theme.colors.accent else Theme.colors.stroke,
				thickness = if reached and not claimed and reward and not locked then 3 else 1.5,
			},
		}, parent)
		Kit.new("TextLabel", {
			Position = UDim2.fromOffset(6, 3),
			Size = UDim2.new(1, -12, 0, 14),
			Text = if isPremiumTrack then "Premium" else "Gratis",
			Font = Theme.font.bold,
			TextSize = Theme.textSize.tiny,
			TextColor3 = if isPremiumTrack then Theme.colors.accent else Theme.colors.textDim,
		}, cell)

		if reward == nil then
			Kit.new("TextLabel", {
				Position = UDim2.fromOffset(6, 20),
				Size = UDim2.new(1, -12, 1, -26),
				Text = "–",
				TextColor3 = Theme.colors.textDim,
				TextXAlignment = Enum.TextXAlignment.Center,
			}, cell)
			return cell
		end
		local colorKey = REWARD_COLORS[reward.type]
		Kit.new("TextLabel", {
			Position = UDim2.fromOffset(6, 20),
			Size = UDim2.new(1, -12, 1, -54),
			Text = reward.text or "Belohnung",
			TextColor3 = if colorKey then Theme.colors[colorKey] else Theme.colors.text,
			TextSize = Theme.textSize.small,
			Font = Theme.font.bold,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
		}, cell)

		local bottom = UDim2.new(0.5, 0, 1, -5)
		if claimed then
			Kit.new("TextLabel", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = bottom,
				Size = UDim2.new(1, -12, 0, 26),
				Text = "Abgeholt",
				TextColor3 = Theme.colors.success,
				Font = Theme.font.bold,
				TextSize = Theme.textSize.small,
				TextXAlignment = Enum.TextXAlignment.Center,
			}, cell)
		elseif locked then
			Kit.new("TextLabel", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = bottom,
				Size = UDim2.new(1, -12, 0, 26),
				Text = "Nur mit Premium",
				TextColor3 = Theme.colors.textDim,
				TextSize = Theme.textSize.tiny + 1,
				TextXAlignment = Enum.TextXAlignment.Center,
			}, cell)
		elseif reached then
			Kit.button({
				parent = cell,
				text = "Abholen",
				style = "success",
				size = UDim2.new(1, -12, 0, 28),
				position = bottom,
				anchor = Vector2.new(0.5, 1),
				textSize = Theme.textSize.small,
				onClick = function()
					claim(track, tier)
				end,
			})
		else
			Kit.new("TextLabel", {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = bottom,
				Size = UDim2.new(1, -12, 0, 26),
				Text = "Noch nicht erreicht",
				TextColor3 = Theme.colors.textDim,
				TextSize = Theme.textSize.tiny + 1,
				TextXAlignment = Enum.TextXAlignment.Center,
			}, cell)
		end
		return cell
	end

	local function renderHeader(season)
		Kit.clear(headerFrame)
		local seasonName = if season.season and season.season.displayName then season.season.displayName else "Saison"
		Kit.new("TextLabel", {
			Position = UDim2.fromOffset(12, 6),
			Size = UDim2.new(0.55, 0, 0, 26),
			Text = `{seasonName}   |   Stufe {season.tier or 0} / {season.tierCount or 50}`,
			Font = Theme.font.black,
			TextSize = Theme.textSize.large,
		}, headerFrame)
		endLabel = Kit.new("TextLabel", {
			Position = UDim2.fromOffset(12, 34),
			Size = UDim2.new(0.55, 0, 0, 20),
			Text = "",
			TextColor3 = Theme.colors.textDim,
			TextSize = Theme.textSize.small + 1,
		}, headerFrame)
		local needed = season.xpForNextTier or 0
		local into = season.xpIntoTier or 0
		local atMax = (season.tier or 0) >= (season.tierCount or 50)
		Kit.progress({
			parent = headerFrame,
			position = UDim2.fromOffset(12, 60),
			size = UDim2.new(0.55, 0, 0, 22),
			value = if atMax or needed <= 0 then 1 else math.clamp(into / needed, 0, 1),
			color = Theme.colors.info,
			text = if atMax then "Höchste Stufe erreicht" else `{Kit.fmt.int(into)} / {Kit.fmt.int(needed)} XP bis zur nächsten Stufe`,
		})
		if season.xpPerWin then
			Kit.new("TextLabel", {
				Position = UDim2.fromOffset(12, 84),
				Size = UDim2.new(0.55, 0, 0, 16),
				Text = `Pass-XP: {Kit.fmt.int(season.xp or 0)}   |   {season.xpPerWin} XP pro Sieg`,
				TextColor3 = Theme.colors.textDim,
				TextSize = Theme.textSize.tiny + 1,
			}, headerFrame)
		end

		-- rechts: Premium und Alle abholen
		local right = Kit.new("Frame", {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -12, 0, 8),
			Size = UDim2.new(0.38, 0, 1, -16),
			list = { dir = "V", gap = 6, ha = "Right" },
		}, headerFrame)
		if season.premium then
			Kit.pill(right, "Premium aktiv", Theme.colors.accent).LayoutOrder = 1
		else
			local offer = premiumOffer()
			local price = if offer.priceRobux and offer.priceRobux > 0 then ` ({Kit.fmt.int(offer.priceRobux)} Robux)` else ""
			Kit.button({
				parent = right,
				text = `Premium kaufen{price}`,
				style = "primary",
				width = 220,
				height = 38,
				layoutOrder = 1,
				enabled = offer.available ~= false,
				textSize = Theme.textSize.small + 1,
				onClick = function()
					ctx.purchase.buy(offer)
				end,
			})
		end
		local claimable = season.claimable or {}
		local count = (claimable.free or 0) + (if season.premium then claimable.premium or 0 else 0)
		Kit.button({
			parent = right,
			text = if count > 0 then `Alle abholen ({count})` else "Alle abholen",
			style = "success",
			width = 220,
			height = 38,
			layoutOrder = 2,
			enabled = count > 0,
			textSize = Theme.textSize.small + 1,
			onClick = claimAll,
		})
	end

	local function render(scrollToCurrent: boolean?)
		local season = State.get("season")
		if scroll == nil then
			return
		end
		local oldPosition = scroll.CanvasPosition
		Kit.clear(scroll)
		if season == nil then
			Kit.clear(headerFrame)
			Kit.new("TextLabel", {
				Size = UDim2.fromScale(1, 1),
				Text = "Der Saison-Pass wird geladen ...",
				TextColor3 = Theme.colors.textDim,
				TextXAlignment = Enum.TextXAlignment.Center,
			}, headerFrame)
			return
		end
		renderHeader(season)
		for index, tierData in season.tiers do
			local reached = tierData.tier <= (season.tier or 0)
			local column = Kit.new("Frame", {
				Name = "Tier" .. tierData.tier,
				Size = UDim2.new(0, SETTINGS.columnWidth, 1, 0),
				LayoutOrder = index,
			}, scroll)
			Kit.new("TextLabel", {
				Size = UDim2.new(1, 0, 0, 24),
				Text = `Stufe {tierData.tier}`,
				Font = Theme.font.black,
				TextSize = Theme.textSize.body,
				TextColor3 = if reached then Theme.colors.accent else Theme.colors.textDim,
				TextXAlignment = Enum.TextXAlignment.Center,
			}, column)
			local free = rewardCell(column, season, tierData, "free")
			free.Position = UDim2.fromOffset(0, 26)
			free.Size = UDim2.new(1, 0, 0.5, -29)
			local premium = rewardCell(column, season, tierData, "premium")
			premium.Position = UDim2.new(0, 0, 0.5, 1)
			premium.Size = UDim2.new(1, 0, 0.5, -1)
		end
		if scrollToCurrent then
			task.defer(function()
				task.wait()
				if scroll and scroll.Parent then
					local x = math.max(0, ((season.tier or 1) - 1) * (SETTINGS.columnWidth + SETTINGS.columnGap) - SETTINGS.scrollLead)
					scroll.CanvasPosition = Vector2.new(x, 0)
				end
			end)
		else
			task.defer(function()
				if scroll and scroll.Parent then
					scroll.CanvasPosition = oldPosition
				end
			end)
		end
	end

	local function updateCountdown()
		local season = State.get("season")
		if endLabel == nil or endLabel.Parent == nil or season == nil or season.season == nil then
			return
		end
		local remaining = Util.secondsUntil(season.season.endsAt)
		endLabel.Text = if remaining > 0 then `Saison endet in {Kit.fmt.longDuration(remaining)}` else "Saison endet gleich"
	end

	---------------------------------------------------------------------------
	-- Aufbau
	---------------------------------------------------------------------------
	local content = win.content
	local headerHeight = if compact then SETTINGS.headerHeightCompact else SETTINGS.headerHeight
	headerFrame = Kit.new("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, headerHeight),
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0,
		corner = Theme.corner.m,
	}, content)
	scroll = Kit.new("ScrollingFrame", {
		Name = "Tiers",
		Position = UDim2.fromOffset(0, headerHeight + 8),
		Size = UDim2.new(1, 0, 1, -(headerHeight + 8)),
		ScrollingDirection = Enum.ScrollingDirection.X,
		AutomaticCanvasSize = Enum.AutomaticSize.X,
		ScrollBarThickness = 8,
		list = { dir = "H", gap = SETTINGS.columnGap },
	}, content)

	State.on("season", function()
		if win.isOpen() then
			render(false)
		end
	end)
	State.on("monetization", function()
		if win.isOpen() and State.get("season") then
			render(false)
		end
	end)

	handle.open = function()
		win.open()
		render(true)
		tickToken += 1
		local mine = tickToken
		task.spawn(function()
			while win.isOpen() and mine == tickToken do
				updateCountdown()
				task.wait(SETTINGS.tickSeconds)
			end
		end)
	end
	handle.close = win.close
	handle.isOpen = win.isOpen
	return handle
end
