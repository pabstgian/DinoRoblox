--!nonstrict
--[[
	MenuController/DinoPanel.luau – Detail-Ansicht eines Dinos (Agent 28).

	Zeigt: grosse 3D-Vorschau (dreht sich), Name, Seltenheit, Variante, Level mit XP-Balken, Stats (HP, Angriff,
	Verteidigung, Tempo), Spezial, Passiv (Hybride), Fakt und Aktions-Knöpfe (Verkaufen, Fossilisieren, Begleiter,
	Team, Favorit, Sperren). Wird im Inventar (rechts) und als Fenster auf kleinen Bildschirmen benutzt.

	    local panel = DinoPanel.new(ctx, { parent = frame, size = UDim2.fromScale(1, 1), actions = true })
	    panel.show(dino)      -- Inventar-Eintrag oder nil (zeigt "Wähle einen Dino")
	    panel.refresh()       -- nach einem Inventar-Update (holt den Dino per uid neu)
	    panel.getUid()
	    panel.destroy()
]]

local DinoInfo = require(script.Parent.DinoInfo)
local State = require(script.Parent.State)

local DinoPanel = {}

---------------------------------------------------------------------------
-- Offene Werte
---------------------------------------------------------------------------
local SETTINGS = {
	previewHeight = 190,
	previewHeightCompact = 150,
	--- Detailgrad der grossen Vorschau ("full" schöner, "low" schneller). STUDIO-TEST: auf einem schwachen Handy prüfen.
	previewDetailPc = "full",
	previewDetailTouch = "low",
	buttonHeight = 40,
}

function DinoPanel.new(ctx, opts)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local actions = ctx.actions

	local showActions = opts.actions ~= false
	local compact = Kit.isCompact()

	local scroll = Kit.new("ScrollingFrame", {
		Name = "DinoPanel",
		Size = opts.size or UDim2.fromScale(1, 1),
		Position = opts.position,
		LayoutOrder = opts.layoutOrder or 0,
		BackgroundColor3 = Theme.colors.panel,
		BackgroundTransparency = 0,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		corner = Theme.corner.m,
		pad = 10,
		list = { dir = "V", gap = 8 },
	}, opts.parent)

	local panel = {}
	local currentUid = nil
	local currentDino = nil

	-- Platzhalter (kein Dino gewählt)
	local placeholder = Kit.label({
		parent = scroll,
		name = "Placeholder",
		text = "Wähle einen Dino, um Details zu sehen.",
		color = Theme.colors.textDim,
		align = "Center",
		textSize = Theme.textSize.body,
	})
	placeholder.Size = UDim2.new(1, 0, 0, 80)
	placeholder.AutomaticSize = Enum.AutomaticSize.None

	-- Inhalt
	local content = Kit.new("Frame", {
		Name = "Content",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Visible = false,
		list = { dir = "V", gap = 8 },
	}, scroll)

	local previewHeight = if compact then SETTINGS.previewHeightCompact else SETTINGS.previewHeight
	local previewFrame = Kit.new("Frame", {
		Name = "Preview",
		Size = UDim2.new(1, 0, 0, previewHeight),
		LayoutOrder = 1,
		BackgroundColor3 = Theme.colors.panelDark,
		BackgroundTransparency = 0,
		corner = Theme.corner.m,
		ClipsDescendants = true,
	}, content)
	local previewStroke = Kit.new("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Thickness = 2,
		Color = Theme.colors.stroke,
	}, previewFrame)
	local viewport = nil
	local viewportKey = ""

	local nameLabel = Kit.label({
		parent = content,
		name = "Name",
		text = "",
		textSize = Theme.textSize.header,
		bold = true,
		layoutOrder = 2,
	})
	local pillRow = Kit.new("Frame", {
		Name = "Pills",
		Size = UDim2.new(1, 0, 0, 22),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
		list = { dir = "H", gap = 5, va = "Center", wrap = true },
	}, content)
	local levelLabel = Kit.label({
		parent = content,
		name = "Level",
		text = "",
		bold = true,
		layoutOrder = 4,
	})
	local xpBar = Kit.progress({
		parent = content,
		height = 18,
		value = 0,
		color = Theme.colors.info,
		layoutOrder = 5,
	})
	local statsFrame = Kit.new("Frame", {
		Name = "Stats",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 6,
		list = { dir = "V", gap = 2 },
	}, content)
	local textFrame = Kit.new("Frame", {
		Name = "Texts",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 7,
		list = { dir = "V", gap = 6 },
	}, content)
	local buttonFrame = Kit.new("Frame", {
		Name = "Buttons",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 8,
		list = { dir = "H", gap = 6, wrap = true },
	}, content)

	local rainbowPreviewStop = nil

	local function addStat(name: string, value: string, color: Color3, order: number)
		local row = Kit.statRow(statsFrame, name, value, color, order)
		return row
	end

	local function actionButton(spec)
		local btn = Kit.button({
			parent = buttonFrame,
			text = spec.text,
			style = spec.style or "secondary",
			width = spec.width or (if compact then 118 else 128),
			height = SETTINGS.buttonHeight,
			textSize = Theme.textSize.small + 1,
			enabled = spec.enabled ~= false,
			layoutOrder = spec.order or 0,
			onClick = spec.onClick,
		})
		if spec.enabled == false and spec.reason then
			Kit.tooltip(btn, spec.reason)
			btn.Activated:Connect(function()
				Kit.toast(spec.reason, "info")
			end)
		end
		return btn
	end

	local function buildButtons(dino, info)
		Kit.clear(buttonFrame)
		if not showActions or actions == nil then
			return
		end
		local name = dino.name or Kit.dinoName(dino.dinoId or "")
		local order = 0
		local function nextOrder()
			order += 1
			return order
		end

		local team = State.get("team") or {}
		local inTeamList = table.find(team, dino.uid) ~= nil
		if dino.inTeam or inTeamList then
			actionButton({
				text = "Aus dem Team",
				order = nextOrder(),
				onClick = function()
					actions.removeFromTeam(dino)
				end,
			})
		else
			actionButton({
				text = "Ins Team",
				style = "primary",
				order = nextOrder(),
				onClick = function()
					actions.addToTeam(dino)
				end,
			})
		end

		actionButton({
			text = if dino.companion then "Begleiter ablegen" else "Als Begleiter",
			style = if dino.companion then "secondary" else "success",
			order = nextOrder(),
			onClick = function()
				actions.toggleCompanion(dino)
			end,
		})

		actionButton({
			text = if dino.favorite then "Kein Favorit" else "Favorit",
			order = nextOrder(),
			onClick = function()
				actions.setFavorite(dino, not dino.favorite)
			end,
		})
		actionButton({
			text = if dino.locked then "Entsperren" else "Sperren",
			order = nextOrder(),
			onClick = function()
				actions.setLocked(dino, not dino.locked)
			end,
		})

		if not dino.fossilized then
			actionButton({
				text = "Fossilisieren",
				style = "info",
				order = nextOrder(),
				enabled = info.canFossilize,
				reason = `Fossilisieren geht erst ab Level {DinoInfo.fossilizeLevel()}.`,
				onClick = function()
					actions.fossilize(dino)
				end,
			})
		end

		local sellable = dino.sellable ~= false
		local sellText = "Verkaufen"
		if type(dino.sellPrice) == "number" and dino.sellPrice > 0 then
			sellText = `Verkaufen ({Kit.fmt.int(dino.sellPrice)})`
		elseif dino.sellPrice == 0 then
			-- Gewöhnlich bis Selten bringen keine Fossilien mehr (statt "Verkaufen (0)").
			sellText = "Freigeben"
		end
		actionButton({
			text = sellText,
			style = "danger",
			order = nextOrder(),
			enabled = sellable,
			reason = DinoInfo.blockSentence(name, dino.blockReason),
			onClick = function()
				actions.sell(dino)
			end,
		})
	end

	local function render(dino)
		local info = DinoInfo.get(dino)
		local rarity = dino.rarity or "Common"
		local variant = dino.variant or "None"
		local name = dino.name or Kit.dinoName(dino.dinoId or "")

		-- Vorschau
		previewFrame.BackgroundColor3 = Theme.rarityDark(rarity, 0.35)
		previewStroke.Color = Theme.rarityColor(rarity)
		previewStroke.Thickness = Theme.rarityStroke(rarity)
		if Theme.isRainbowRarity(rarity) then
			if rainbowPreviewStop == nil then
				rainbowPreviewStop = Kit.rainbow(previewStroke, "Color")
			end
		elseif rainbowPreviewStop ~= nil then
			rainbowPreviewStop()
			rainbowPreviewStop = nil
		end
		local key = `{dino.dinoId}|{variant}`
		if key ~= viewportKey then
			viewportKey = key
			if Kit.Settings.use3D then
				if viewport == nil then
					viewport = Kit.dinoViewport({
						parent = previewFrame,
						spin = true,
						priority = true,
						detail = if Kit.isMobile() then SETTINGS.previewDetailTouch else SETTINGS.previewDetailPc,
						fit = 0.95,
					})
				end
				viewport.setDino(dino.dinoId, variant, false)
			end
		end

		-- Name, Marken
		nameLabel.Text = name
		Kit.clear(pillRow)
		local rarityPill = Kit.pill(pillRow, Theme.rarityName(rarity), Theme.rarityColor(rarity))
		if Theme.isRainbowRarity(rarity) then
			Kit.rainbow(rarityPill, "BackgroundColor3")
		end
		if variant ~= "None" then
			local variantPill = Kit.pill(pillRow, Theme.variantName(variant), Theme.variantColor(variant), Theme.colors.textDark)
			if variant == "Shadow" or variant == "Galaxy" then
				variantPill.BackgroundColor3 = Theme.variantTextColor(variant)
			end
			if Theme.isRainbowVariant(variant) then
				Kit.rainbow(variantPill, "BackgroundColor3")
			end
		end
		if dino.fossilized then
			Kit.pill(pillRow, "Fossil", Color3.fromRGB(205, 190, 150))
		end
		if info.kind == "Hybrid" or dino.isHybrid then
			Kit.pill(pillRow, "Hybrid", Color3.fromRGB(110, 220, 230))
		end
		if dino.inTeam then
			Kit.pill(pillRow, "Team", Color3.fromRGB(240, 120, 70))
		end
		if dino.companion then
			Kit.pill(pillRow, "Begleiter", Color3.fromRGB(110, 210, 140))
		end
		if dino.inPark then
			Kit.pill(pillRow, "Park", Color3.fromRGB(110, 170, 250))
		end
		if dino.inTrade then
			Kit.pill(pillRow, "Handel", Color3.fromRGB(230, 200, 90))
		end
		if dino.locked then
			Kit.pill(pillRow, "Schutz", Color3.fromRGB(190, 190, 205))
		end
		if dino.favorite then
			Kit.pill(pillRow, "Favorit", Color3.fromRGB(255, 210, 90))
		end

		-- Level und XP
		local level = dino.level or 1
		levelLabel.Text = `Level {level}`
		if info.xpNeeded > 0 then
			local xp = dino.xp or 0
			xpBar.set(math.clamp(xp / info.xpNeeded, 0, 1), `{Kit.fmt.int(xp)} / {Kit.fmt.int(info.xpNeeded)} XP`)
		else
			xpBar.set(1, "Maximales Level")
			xpBar.setColor(Theme.colors.warning)
		end
		if info.xpNeeded > 0 then
			xpBar.setColor(Theme.colors.info)
		end

		-- Stats
		Kit.clear(statsFrame)
		local stats = info.stats
		if stats then
			addStat(Theme.statNames.hp, Kit.fmt.int(stats.hp), Theme.statColor("hp"), 1)
			addStat(Theme.statNames.attack, Kit.fmt.int(stats.attack), Theme.statColor("attack"), 2)
			addStat(Theme.statNames.defense, Kit.fmt.int(stats.defense), Theme.statColor("defense"), 3)
			addStat(Theme.statNames.speed, Kit.fmt.int(stats.speed), Theme.statColor("speed"), 4)
		end
		if info.special then
			local power = info.special.power
			local value = tostring(info.special.name or "?")
			addStat(Theme.statNames.special, value, Theme.statColor("special"), 5)
			if power ~= nil then
				addStat("Spezial-Stärke", tostring(power), Theme.statColor("special"), 6)
			end
		end
		addStat("Seltenheit", Theme.rarityName(rarity), Theme.rarityColor(rarity), 7)
		addStat("Variante", Theme.variantName(variant), Theme.variantTextColor(variant), 8)

		-- Texte
		Kit.clear(textFrame)
		if info.special and type(info.special.description) == "string" then
			Kit.label({
				parent = textFrame,
				text = `{info.special.name}: {info.special.description}`,
				textSize = Theme.textSize.small,
				color = Theme.colors.text,
				layoutOrder = 1,
			})
		end
		if info.passive and type(info.passive.description) == "string" then
			Kit.label({
				parent = textFrame,
				text = `Passiv: {info.passive.description}`,
				textSize = Theme.textSize.small,
				color = Theme.colors.luck,
				layoutOrder = 2,
			})
		end
		if info.fact then
			Kit.label({
				parent = textFrame,
				text = info.fact,
				textSize = Theme.textSize.small,
				color = Theme.colors.textDim,
				layoutOrder = 3,
			})
		end

		buildButtons(dino, info)
	end

	panel.frame = scroll

	--- Dino anzeigen (oder nil).
	panel.show = function(dino)
		currentDino = dino
		currentUid = if dino then dino.uid else nil
		if dino == nil then
			placeholder.Visible = true
			content.Visible = false
			return
		end
		placeholder.Visible = false
		content.Visible = true
		render(dino)
	end

	--- Nach einem Inventar-Update: den Dino mit derselben uid neu laden. Ist er weg, zeigt das Panel nichts.
	panel.refresh = function()
		if currentUid == nil then
			return
		end
		local dino = State.getDino(currentUid)
		panel.show(dino)
	end

	panel.getUid = function()
		return currentUid
	end
	panel.getDino = function()
		return currentDino
	end
	panel.destroy = function()
		if viewport then
			viewport.destroy()
			viewport = nil
		end
		scroll:Destroy()
	end

	return panel
end

return DinoPanel
