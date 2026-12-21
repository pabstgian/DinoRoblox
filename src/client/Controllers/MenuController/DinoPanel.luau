--!nonstrict
--[[
	MenuController/DinoPanel.luau – Detail-Ansicht eines Dinos (Agent 28).

	Zeigt: grosse 3D-Vorschau (dreht sich), Name, Seltenheit, Variante, Level mit XP-Balken, Stats (HP, Angriff,
	Verteidigung, Tempo), Spezial, Passiv (Hybride), Fakt und Aktions-Knöpfe (Verkaufen, Fossilisieren, Pet,
	Team, Favorit, Sperren). Wird im Inventar (rechts) und als Fenster auf kleinen Bildschirmen benutzt.

	UI-Stil-Runde 08.12.2026 (Roblox-Stil): Vorschau mit Seltenheits-Verlauf und -Rand (Glanz ab Legendär), Name gross
	in der Titelschrift, Marken mit Emoji, Level gross ("Lv 12") neben dem XP-Balken, Stats als Marken mit Emoji und
	grosser Zahl (DinoPanel.statChips, auch im DNA-Labor), Knöpfe mit Icons in zwei Spalten, "Verkaufen" breit unten.

	    local panel = DinoPanel.new(ctx, { parent = frame, size = UDim2.fromScale(1, 1), actions = true })
	    panel.show(dino)      -- Inventar-Eintrag oder nil (zeigt "Wähle einen Dino")
	    panel.refresh()       -- nach einem Inventar-Update (holt den Dino per uid neu)
	    panel.getUid()
	    panel.destroy()
	    DinoPanel.statChips(ctx, parent, stats, layoutOrder)   -- Stat-Marken ❤️ 120  ⚔️ 45 ... (Frame, bricht um)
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
	buttonHeight = 44,
	--- Höhe einer Stat-Marke.
	chipHeight = 30,
}

--- Stat-Marken: Emoji + grosse Zahl in der Stat-Farbe (Tooltip: Name des Stats). Rückgabe: Frame (bricht um).
--- stats = { hp, attack, defense, speed } (fehlende Werte werden ausgelassen).
--- 10.12.2026: Pets = Kampf-Team (Config/Companions petsFromTeam): kein eigenes Pet-Ausrüsten mehr.
local PETS_FROM_TEAM = (function(): boolean
	local ok, companions = pcall(function()
		return require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Companions") :: ModuleScript) :: any
	end)
	return ok and type(companions) == "table" and companions.petsFromTeam == true
end)()

function DinoPanel.statChips(ctx, parent, stats, layoutOrder: number?)
	local Kit = ctx.Kit
	local Theme = ctx.Theme
	local row = Kit.new("Frame", {
		Name = "StatChips",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = layoutOrder or 0,
		list = { dir = "H", gap = 6, wrap = true, ha = "Center" },
	}, parent)
	if type(stats) ~= "table" then
		return row
	end
	for index, stat in DinoInfo.statOrder do
		local value = tonumber(stats[stat])
		if value ~= nil then
			local chip = Kit.new("Frame", {
				Name = "Stat_" .. stat,
				Size = UDim2.fromOffset(0, SETTINGS.chipHeight),
				AutomaticSize = Enum.AutomaticSize.X,
				LayoutOrder = index,
				BackgroundColor3 = Theme.colors.panelDark,
				BackgroundTransparency = 0,
				corner = Theme.corner.round,
				stroke = { color = Theme.colors.outline, thickness = 1.5 },
				pad = { l = 6, r = 10 },
				list = { dir = "H", gap = 4, va = "Center" },
			}, row)
			Kit.icon({
				parent = chip,
				emoji = DinoInfo.statIcons[stat] or "•",
				size = SETTINGS.chipHeight - 8,
				layoutOrder = 1,
			})
			Kit.new("TextLabel", {
				Name = "Value",
				Size = UDim2.fromOffset(0, SETTINGS.chipHeight),
				AutomaticSize = Enum.AutomaticSize.X,
				LayoutOrder = 2,
				Text = (require(game:GetService("ReplicatedStorage").Shared.Config.Luck) :: any).formatStat(value),
				Font = Theme.font.title,
				TextSize = Theme.textSize.body + 1,
				TextColor3 = Theme.statColor(stat),
			}, chip)
			Kit.tooltip(chip, Theme.statNames[stat] or stat)
		end
	end
	return row
end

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
		stroke = { color = Theme.colors.stroke },
		pad = 10,
		list = { dir = "V", gap = 8 },
	}, opts.parent)

	local panel = {}
	local currentUid = nil
	local currentDino = nil

	-- Platzhalter (kein Dino gewählt)
	local placeholder = Kit.new("Frame", {
		Name = "Placeholder",
		Size = UDim2.new(1, 0, 0, 150),
	}, scroll)
	Kit.icon({
		parent = placeholder,
		name = "inventory",
		size = 56,
		position = UDim2.new(0.5, 0, 0, 20),
		anchor = Vector2.new(0.5, 0),
	})
	Kit.label({
		parent = placeholder,
		text = "Tap a dino.",
		color = Theme.colors.textDim,
		bold = true,
		align = "Center",
		textSize = Theme.textSize.body,
		size = UDim2.new(1, 0, 0, 40),
		position = UDim2.fromOffset(0, 86),
	})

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
	local previewGradient = Kit.gradient(previewFrame, Theme.rarityGradient("Common"))
	local previewStroke = Kit.new("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
		Thickness = Theme.strokeWidth.card,
		Color = Theme.colors.stroke,
	}, previewFrame)
	local viewport = nil
	local viewportKey = ""

	local nameLabel = Kit.label({
		parent = content,
		name = "Name",
		text = "",
		textSize = Theme.textSize.header + 2,
		title = true,
		align = "Center",
		layoutOrder = 2,
	})
	local pillRow = Kit.new("Frame", {
		Name = "Pills",
		Size = UDim2.new(1, 0, 0, 22),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 3,
		list = { dir = "H", gap = 5, va = "Center", ha = "Center", wrap = true },
	}, content)
	-- Level gross links, XP-Balken rechts daneben
	local levelRow = Kit.new("Frame", {
		Name = "LevelRow",
		Size = UDim2.new(1, 0, 0, 32),
		LayoutOrder = 4,
	}, content)
	local levelLabel = Kit.new("TextLabel", {
		Name = "Level",
		Size = UDim2.new(0, 78, 1, 0),
		Text = "",
		Font = Theme.font.title,
		TextSize = Theme.textSize.large + 1,
		TextColor3 = Theme.colors.text,
	}, levelRow)
	local xpBar = Kit.progress({
		parent = levelRow,
		size = UDim2.new(1, -84, 0, 22),
		position = UDim2.new(0, 84, 0.5, -11),
		value = 0,
		color = Theme.colors.info,
	})
	local statsFrame = Kit.new("Frame", {
		Name = "Stats",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		LayoutOrder = 6,
		list = { dir = "V", gap = 4 },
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
		pad = { t = 4, b = 4 },
	}, content)

	local rainbowPreviewStop = nil
	local shinePreviewStop = nil
	local shineRarity = nil

	--- Knopf in der Aktions-Liste: zwei Spalten (halbe Breite), `wide` = ganze Breite.
	local function actionButton(spec)
		local btn = Kit.button({
			parent = buttonFrame,
			text = spec.text,
			icon = spec.icon,
			style = spec.style or "secondary",
			size = if spec.wide then UDim2.new(1, 0, 0, SETTINGS.buttonHeight + 2) else UDim2.new(0.5, -3, 0, SETTINGS.buttonHeight),
			textSize = if spec.wide then Theme.textSize.body + 1 else Theme.textSize.small + 2,
			enabled = spec.enabled ~= false,
			layoutOrder = spec.order or 0,
			onClick = spec.onClick,
		})
		if spec.tip then
			Kit.tooltip(btn, spec.tip)
		end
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
				text = "Remove from team",
				icon = "team",
				order = nextOrder(),
				onClick = function()
					actions.removeFromTeam(dino)
				end,
			})
		else
			actionButton({
				text = "Add to team",
				icon = "team",
				style = "primary",
				order = nextOrder(),
				onClick = function()
					actions.addToTeam(dino)
				end,
			})
		end

		if not PETS_FROM_TEAM then
			actionButton({
				text = if dino.companion then "Unequip" else "Pet",
				icon = "coins",
				style = if dino.companion then "secondary" else "success",
				order = nextOrder(),
				tip = if dino.companion then "Unequip pet" else "Equip as pet (follows you, earns coins)",
				onClick = function()
					actions.toggleCompanion(dino)
				end,
			})
		end

		actionButton({
			text = if dino.favorite then "No fav" else "Favorite",
			icon = "star",
			order = nextOrder(),
			onClick = function()
				actions.setFavorite(dino, not dino.favorite)
			end,
		})
		actionButton({
			text = if dino.locked then "Unlock" else "Lock",
			icon = "lock",
			order = nextOrder(),
			onClick = function()
				actions.setLocked(dino, not dino.locked)
			end,
		})

		if not dino.fossilized then
			actionButton({
				text = "Fossil",
				icon = "currency",
				style = "info",
				order = nextOrder(),
				enabled = info.canFossilize,
				tip = if info.canFossilize then "Fossilize" else nil,
				reason = `Fossilizing unlocks at level {DinoInfo.fossilizeLevel()}.`,
				onClick = function()
					actions.fossilize(dino)
				end,
			})
		end

		local sellable = dino.sellable ~= false
		-- Münzen-Wirtschaft 08.12.2026: Verkaufspreis in Münzen (Inventar-Schnappschuss sellCurrency = "Coins").
		-- Nennt der Server ausdrücklich eine andere Währung, bleibt das Fossil-Zeichen.
		local inventory = State.get("inventory")
		local sellCurrency = if type(inventory) == "table" then inventory.sellCurrency else nil
		local sellIcon = if sellCurrency == nil or sellCurrency == "Coins" then Theme.emoji("coins") else Theme.emoji("currency")
		local sellText = "Sell"
		if type(dino.sellPrice) == "number" and dino.sellPrice > 0 then
			sellText = `Sell · {sellIcon} {Kit.fmt.int(dino.sellPrice)}`
		elseif dino.sellPrice == 0 then
			-- Preis 0: Verkauf bringt nichts, macht nur Platz frei (statt "Verkaufen (0)").
			sellText = "Release"
		end
		actionButton({
			text = sellText,
			icon = "sell",
			style = "danger",
			wide = true,
			order = 100,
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

		-- Vorschau: Seltenheits-Verlauf und -Rand, Glanz ab Legendär, Regenbogen bei Secret
		previewFrame.BackgroundColor3 = Color3.new(1, 1, 1)
		previewGradient.Color = Theme.rarityGradient(rarity)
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
		local wantShine = Theme.rarityGlow(rarity) and not Theme.isRainbowRarity(rarity)
		if wantShine then
			if shinePreviewStop == nil or shineRarity ~= rarity then
				if shinePreviewStop then
					shinePreviewStop()
				end
				shinePreviewStop = Kit.shine(previewStroke, Theme.rarityColor(rarity))
				shineRarity = rarity
			end
			-- Der Verlauf färbt den Rand (Seltenheitsfarbe mit weissem Lichtstreifen): Grundfarbe weiss.
			previewStroke.Color = Color3.new(1, 1, 1)
		elseif shinePreviewStop then
			shinePreviewStop()
			shinePreviewStop = nil
			shineRarity = nil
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
			Kit.pill(pillRow, "🦴 Fossil", Theme.colors.currency)
		end
		if info.kind == "Hybrid" or dino.isHybrid then
			Kit.pill(pillRow, `{Theme.emoji("dna")} Hybrid`, Theme.colors.info)
		end
		if dino.inTeam then
			Kit.pill(pillRow, `{Theme.emoji("team")} Team`, Theme.colors.accent)
		end
		if dino.companion then
			Kit.pill(pillRow, `{Theme.emoji("coins")} Pet`, Theme.colors.success)
		end
		if dino.inPark then
			Kit.pill(pillRow, `{Theme.emoji("park")} Park`, Theme.colors.info)
		end
		if dino.inTrade then
			Kit.pill(pillRow, `{Theme.emoji("trade")} Handel`, Theme.colors.warning)
		end
		if dino.vault then
			Kit.pill(pillRow, `{Theme.emoji("lock")} Vault: from {dino.vault}`, Theme.colors.disabledText)
		end
		if dino.locked then
			Kit.pill(pillRow, `{Theme.emoji("lock")} Schutz`, Theme.colors.disabledText)
		end
		if dino.favorite then
			Kit.pill(pillRow, `{Theme.emoji("star")} Favorit`, Theme.colors.currency)
		end

		-- Level und XP
		local level = dino.level or 1
		levelLabel.Text = `Lv {level}`
		if info.xpNeeded > 0 then
			local xp = dino.xp or 0
			xpBar.set(math.clamp(xp / info.xpNeeded, 0, 1), `{Kit.fmt.int(xp)} / {Kit.fmt.int(info.xpNeeded)} XP`)
			xpBar.setColor(Theme.colors.info)
		else
			xpBar.set(1, "MAX")
			xpBar.setColor(Theme.colors.warning)
		end

		-- Stats als Marken, Spezial darunter
		Kit.clear(statsFrame)
		if info.stats then
			DinoPanel.statChips(ctx, statsFrame, info.stats, 1)
		end
		if info.special then
			local power = info.special.power
			local text = `{DinoInfo.statIcons.special} {tostring(info.special.name or "?")}`
			if power ~= nil then
				text ..= ` · {tostring(power)}`
			end
			local special = Kit.label({
				parent = statsFrame,
				text = text,
				textSize = Theme.textSize.body,
				title = true,
				align = "Center",
				color = Theme.statColor("special"),
				layoutOrder = 2,
			})
			Kit.tooltip(special, if power ~= nil then `{Theme.statNames.special} (power {tostring(power)})` else Theme.statNames.special)
		end

		-- Texte
		Kit.clear(textFrame)
		if info.special and type(info.special.description) == "string" then
			Kit.label({
				parent = textFrame,
				text = info.special.description,
				textSize = Theme.textSize.small,
				color = Theme.colors.text,
				layoutOrder = 1,
			})
		end
		if info.passive and type(info.passive.description) == "string" then
			Kit.label({
				parent = textFrame,
				text = `Passive: {info.passive.description}`,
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
				font = Theme.font.light,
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
