--!nonstrict
--[[
	UIStyle/Screens/Inventar/DinoDetail.luau – Detail-Tafel eines Dinos (Phase 2 UI, Agent INVENTAR, 09.12.2026).

	Öffnet sich über dem Inventar (Band "dialogs"), wenn man auf eine Karte tippt:
	  links   die Karte gross (Kit.card mit 3D, auch auf schwachen Handys: nur eine)
	  rechts  Marken (Seltenheit, Variante, Fossil, Hybrid, Team, Pet, Park, Handel, Schutz, Favorit),
	          Level mit XP-Balken, Werte (❤️ ⚔️ 🛡️ 💨), Spezial-Fähigkeit, Knöpfe:
	          Team · Pet · Favorit · Schutz · Fossil · Verkaufen
	Wenig Text, klare Icons. Alle Aktionen über ctx.actions (MenuController/Actions.luau), der Server entscheidet.
	Verkaufen und Fossil schliessen zuerst die Detail-Tafel (deren Bestätigung liegt im selben Band).

	    local detail = DinoDetail.new(ctx)
	    detail.show(dino)   detail.refresh()   detail.close()   detail.isOpen()   detail.getUid()
]]

local UIStyle = script.Parent.Parent.Parent
local Kit = require(UIStyle.Kit)
local Theme = require(UIStyle.Theme)
local DinoCards = require(script.Parent.DinoCards)

local Christmas = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Christmas"))

local DinoDetail = {}

--- Offene Werte.
DinoDetail.SETTINGS = {
	size = Vector2.new(720, 470),
	cardWidth = 220,
	cardWidthCompact = 150,
	buttonSize = Vector2.new(150, 44),
	buttonSizeCompact = Vector2.new(124, 38),
	pillHeight = 26,
	chipHeight = 34,
}

local STAT_ICONS = { hp = "hp", attack = "attack", defense = "defense", speed = "speed" }
local STAT_ORDER = { "hp", "attack", "defense", "speed" }
local STAT_COLORS = {
	hp = Theme.colors.health,
	attack = Theme.colors.damage,
	defense = Theme.hex("#7FB2FF"),
	speed = Theme.hex("#7CF2D0"),
}

--- Marke (Pille) mit Text in einer Farbe.
local function pill(parent: Instance, text: string, color: Color3, order: number): Frame
	local h = DinoDetail.SETTINGS.pillHeight
	local frame: Frame = Kit.new("Frame", {
		Name = "Pill",
		Size = UDim2.fromOffset(0, h),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = order,
		BackgroundColor3 = color,
		BackgroundTransparency = 0,
		corner = Theme.corner.round,
		stroke = { color = Theme.colors.outline, thickness = 2 },
		pad = { l = 10, r = 10 },
	}, parent)
	Kit.text({
		Name = "Text",
		text = text,
		size = Theme.textSize.small + 1,
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
	}, frame)
	return frame
end

--- opts (optional): onFeed(dino) = Knopf "Füttern" zeigen (12.12.2026, Inventar startet den Füttern-Modus).
function DinoDetail.new(ctx, opts: { [string]: any }?)
	local options = opts or {}
	local S = DinoDetail.SETTINGS
	local State = ctx.State
	local DinoInfo = ctx.DinoInfo
	local actions = ctx.actions
	local OldKit = ctx.Kit
	local compact = Kit.isCompact()
	local currentUid: string? = nil

	local panel = Kit.panel({
		name = "DinoDetail",
		title = "Dino",
		icon = "dino",
		family = "collect",
		band = "dialogs",
		size = S.size,
		closeOnDim = true,
	})
	local body: Frame = panel.body
	local cardW = if compact then S.cardWidthCompact else S.cardWidth
	local cell = DinoCards.cell({ parent = body, single = true, width = cardW, onClick = function() end })
	cell.button.Position = UDim2.fromOffset(0, 0)

	local right: ScrollingFrame = Kit.scrollList({
		parent = body,
		name = "Info",
		position = UDim2.fromOffset(cardW + Theme.spacing.l, 0),
		size = UDim2.new(1, -(cardW + Theme.spacing.l), 1, 0),
		gap = Theme.spacing.s,
		pad = { l = 10, r = 12, t = 8, b = 10 }, -- 14.12.2026: Rand links/oben, damit Knopf-Rand nicht abgeschnitten wird
	})
	right.ScrollingDirection = Enum.ScrollingDirection.Y
	local listLayout = right:FindFirstChildOfClass("UIListLayout")
	if listLayout then
		listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	end

	-- Die Vorschau passt sich der tatsächlich verfügbaren Höhe an.
	local function fitDetail(size: Vector2)
		local tiny = panel.compact()
		local pad = if tiny then Theme.spacing.s else Theme.spacing.m
		local header = if tiny then Theme.sizes.headerHeightCompact else Theme.sizes.headerHeight
		local width = math.min(if tiny then S.cardWidthCompact else S.cardWidth,
			math.floor((size.Y - header - 2 * pad - 16) / DinoCards.ASPECT), math.floor(size.X * .32))
		cell.setWidth(width)
		cell.button.Position = UDim2.fromOffset(4, 6)
		local left = width + Theme.spacing.l + 8
		right.Position = UDim2.fromOffset(left, 0)
		right.Size = UDim2.new(1, -left, 1, 0)
	end
	panel.onResize(fitDetail)
	fitDetail(panel.size())

	local handle: any = {}

	local function toast(text: string, kind: string?)
		if OldKit and OldKit.toast then
			OldKit.toast(text, kind or "info")
		end
	end

	--- Knopf im Raster rechts. color = Name oder Paar; allowed = false: grau, Klick zeigt `reason`.
	local function actionButton(parent: Instance, spec: { [string]: any })
		local size = if compact then S.buttonSizeCompact else S.buttonSize
		local action = Kit.button({
			parent = parent,
			name = spec.name,
			text = spec.text,
			icon = spec.icon,
			color = if spec.allowed == false then "inactive" else spec.color,
			size = size,
			textSize = if compact then Theme.textSize.small + 1 else Theme.textSize.body,
			layoutOrder = spec.order,
			sound = spec.sound,
			onClick = function()
				if spec.allowed == false then
					toast(spec.reason or "That's not possible right now.", "warning")
					return
				end
				spec.onClick()
			end,
		})
		local label = action.label
		label.AutomaticSize = Enum.AutomaticSize.None
		label.Size = UDim2.new(1, -(if spec.icon then math.ceil((size.Y - Theme.candy.lipHeight) * .66) + Theme.candy.iconGap else 0), 1, -6)
		label.TextScaled = true
		Kit.new("UITextSizeConstraint", { MaxTextSize = label.TextSize }, label)
	end

	local function render(dino)
		Kit.clear(right)
		local info = DinoInfo.get(dino)
		local name = DinoCards.name(dino)
		panel.setTitle(name)
		cell.set(dino)
		local order = 0
		local function nextOrder(): number
			order += 1
			return order
		end

		-- Marken
		local pills: Frame = Kit.new("Frame", {
			Name = "Pills",
			Size = UDim2.new(1, 0, 0, S.pillHeight),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = nextOrder(),
			list = { dir = "H", gap = 6, va = "Center" },
		}, right)
		local pillsLayout = pills:FindFirstChildOfClass("UIListLayout")
		if pillsLayout then
			pillsLayout.Wraps = true
		end
		local rarity = Theme.rarity(dino.rarity)
		local rp = pill(pills, rarity.name, Theme.shade(rarity.color, 0.8), 1)
		if dino.rarity == "Secret" then
			Kit.fx.rainbowColor(rp, "BackgroundColor3")
		end
		-- 18.12.2026: Limited-Dino (Shop-Paket) bekommt zusätzlich das Schild "LIMITED"
		if DinoCards.isLimited(dino) then
			pill(pills, "⭐ LIMITED", Color3.fromRGB(220, 40, 140), 1)
		end
		local v = Theme.variant(dino.variant)
		if v then
			pill(pills, `{v.symbol} {v.name}`, Theme.shade(v.color, 0.75), 2)
		end
		local extras = {
			{ dino.fossilized, "🦴 Fossil", Theme.hex("#9C7A4A") },
			{ info.kind == "Hybrid" or dino.isHybrid, "🧬 Hybrid", Theme.hex("#2E8FD8") },
			{ dino.inTeam, "⚔️ Team", Theme.hex("#C8452F") },
			{ dino.companion, "💰 Pet", Theme.hex("#2FA52F") },
			{ dino.inPark, "🌴 Park", Theme.hex("#2E9C6A") },
			{ dino.inTrade, "🤝 Trade", Theme.hex("#C98A12") },
			{ dino.vault, "🔒 From " .. tostring(dino.vault), Theme.hex("#5A6075") },
			{ dino.locked, "🔒 Protected", Theme.hex("#5A6075") },
			{ dino.favorite, "⭐ Favorite", Theme.hex("#C99A12") },
		}
		for i, e in extras do
			if e[1] then
				pill(pills, e[2], e[3], 2 + i)
			end
		end

		-- Level und XP
		local levelRow: Frame = Kit.new("Frame", {
			Name = "Level",
			Size = UDim2.new(1, 0, 0, 32),
			LayoutOrder = nextOrder(),
		}, right)
		local level = dino.level or 1
		Kit.text({
			Name = "Lv",
			text = `Lv {level}`,
			font = "title",
			size = Theme.textSize.large,
			align = "Left",
			Size = UDim2.new(0, 84, 1, 0),
		}, levelRow)
		local xpNeeded = tonumber(info.xpNeeded) or 0
		local xp = tonumber(dino.xp) or 0
		Kit.progress({
			parent = levelRow,
			position = UDim2.new(0, 88, 0.5, 0),
			anchor = Vector2.new(0, 0.5),
			size = UDim2.new(1, -92, 0, Theme.sizes.progressHeight),
			color = if xpNeeded > 0 then "info" else "amber",
			value = if xpNeeded > 0 then xp else 1,
			max = if xpNeeded > 0 then xpNeeded else 1,
			text = if xpNeeded > 0 then `{Kit.integer(xp)}/{Kit.integer(xpNeeded)} XP` else "MAX",
		})

		-- Werte
		local statsRow: Frame = Kit.new("Frame", {
			Name = "Stats",
			AutomaticSize = Enum.AutomaticSize.Y,
			Size = UDim2.new(1, 0, 0, S.chipHeight),
			LayoutOrder = nextOrder(),
			list = { dir = "H", gap = 6, va = "Center" },
		}, right)
		local statsLayout = statsRow:FindFirstChildOfClass("UIListLayout")
		if statsLayout then statsLayout.Wraps = true end
		local stats = info.stats or {}
		for i, stat in STAT_ORDER do
			local value = tonumber(stats[stat])
			if value then
				local chip: Frame = Kit.new("Frame", {
					Name = "Stat_" .. stat,
					Size = UDim2.fromOffset(0, S.chipHeight),
					AutomaticSize = Enum.AutomaticSize.X,
					LayoutOrder = i,
					BackgroundColor3 = Theme.colors.field,
					BackgroundTransparency = 0,
					corner = Theme.corner.round,
					stroke = { color = Theme.colors.outline, thickness = 2 },
					pad = { l = 6, r = 10 },
					list = { dir = "H", gap = 4, va = "Center" },
				}, statsRow)
				Kit.icon(STAT_ICONS[stat], S.chipHeight - 10, chip, { LayoutOrder = 1 })
				Kit.text({
					Name = "Value",
					text = Kit.abbreviate(value),
					font = "number",
					size = Theme.textSize.body + 1,
					color = STAT_COLORS[stat],
					Size = UDim2.new(0, 0, 1, 0),
					AutomaticSize = Enum.AutomaticSize.X,
					LayoutOrder = 2,
				}, chip)
			end
		end

		-- Spezial
		local special = info.special
		if type(special) == "table" and special.name then
			local text = `✨ {tostring(special.name)}`
			if type(special.description) == "string" and special.description ~= "" then
				text ..= ": " .. special.description
			end
			Kit.text({
				Name = "Special",
				text = text,
				size = Theme.textSize.small + 1,
				color = Theme.colors.textDim,
				align = "Left",
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				TextWrapped = true,
				LayoutOrder = nextOrder(),
			}, right)
		end

		-- 21.12.2026: Weihnachts-Dinos wachsen mit dem Spieler
		if Christmas.growing[dino.dinoId] then
			Kit.text({
				Name = "Grows",
				text = "🎄 " .. Christmas.growText,
				size = Theme.textSize.small + 1,
				color = Theme.hex("#FFD75E"),
				align = "Left",
				Size = UDim2.new(1, 0, 0, 0),
				AutomaticSize = Enum.AutomaticSize.Y,
				TextWrapped = true,
				LayoutOrder = nextOrder(),
			}, right)
		end

		-- Knöpfe
		local size = if compact then S.buttonSizeCompact else S.buttonSize
		local buttons: Frame = Kit.new("Frame", {
			Name = "Buttons",
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			LayoutOrder = nextOrder(),
			grid = { cell = size, gap = Theme.spacing.m },
		}, right)
		local team = State.get("team") or {}
		local inTeam = dino.inTeam == true or table.find(team, dino.uid) ~= nil
		actionButton(buttons, {
			name = "Team",
			text = if inTeam then "Remove from team" else "Add to team",
			icon = "team",
			color = if inTeam then "amber" else "info",
			order = 1,
			onClick = function()
				if inTeam then
					actions.removeFromTeam(dino)
				else
					actions.addToTeam(dino)
				end
			end,
		})
		actionButton(buttons, {
			name = "Pet",
			text = if dino.companion then "Unequip" else "Pet",
			icon = "coins",
			color = if dino.companion then "amber" else "confirm",
			order = 2,
			onClick = function()
				actions.toggleCompanion(dino)
			end,
		})
		actionButton(buttons, {
			name = "Favorite",
			text = if dino.favorite then "No fav" else "Favorite",
			icon = "star",
			color = "amber",
			order = 3,
			onClick = function()
				actions.setFavorite(dino, not dino.favorite)
			end,
		})
		actionButton(buttons, {
			name = "Lock",
			text = if dino.locked then "Free" else "Protected",
			icon = "lock",
			color = "info",
			order = 4,
			onClick = function()
				actions.setLocked(dino, not dino.locked)
			end,
		})
		if not dino.fossilized then
			actionButton(buttons, {
				name = "Fossil",
				text = "Fossil",
				icon = "currency",
				color = "amber",
				order = 5,
				allowed = info.canFossilize == true,
				reason = `Fossilizing unlocks at level {DinoInfo.fossilizeLevel()}.`,
				onClick = function()
					handle.close()
					actions.fossilize(dino)
				end,
			})
		end
		if dino.dinoId == "Aureon" or dino.dinoId == "Malgrath" then
			actionButton(buttons, {
				name = "ReplayHatch", text = "Hatch scene", color = "amber", order = 0,
				onClick = function()
					local client = script:FindFirstAncestor("Client")
					local reveal = require(client.Controllers.DrawUIController.Reveal)
					if not reveal.godly(dino.dinoId, true) then
						toast("Another scene is running right now.", "info")
					end
				end,
			})
		end
		local sellable = dino.sellable ~= false
		actionButton(buttons, {
			name = "Sell",
			text = if dino.sellPrice == 0 then "Release" else "Sell",
			icon = "sell",
			color = "deny",
			order = 6,
			allowed = sellable,
			reason = DinoInfo.blockSentence(name, dino.blockReason),
			onClick = function()
				handle.close()
				actions.sell(dino)
			end,
		})
	end

	handle.show = function(dino)
		if dino == nil then
			handle.close()
			return
		end
		currentUid = dino.uid
		render(dino)
		panel.open()
	end
	--- Nach einem Inventar-Update: Dino neu laden; ist er weg, schliesst die Tafel.
	handle.refresh = function()
		if currentUid == nil or not panel.isOpen() then
			return
		end
		local dino = State.getDino(currentUid)
		if dino == nil then
			handle.close()
			return
		end
		render(dino)
	end
	handle.close = function()
		currentUid = nil
		panel.close()
	end
	handle.isOpen = panel.isOpen
	handle.getUid = function()
		return currentUid
	end
	return handle
end

return DinoDetail
