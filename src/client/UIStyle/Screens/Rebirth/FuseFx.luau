--!nonstrict
--[[
	UIStyle/Screens/Rebirth/FuseFx.luau – Fusions-Animation des Hybrid-Fusers (Phase 2 UI, Agent REBIRTH).

	Einfache Fassung (jetzt): Die Tafel dunkelt ab, die beiden Eltern-Karten fliegen aus ihren Plätzen in die Mitte,
	drehen sich und schrumpfen, ein weisser Blitz, dann springt die Hybrid-Karte mit Strahlen auf (Kit.fx.pop).
	Darüber der Name, darunter "Neu im Lexikon!" bzw. "Neuer Hybrid entdeckt!". Tippen schliesst (ab
	Settings.skipAfter), sonst nach Settings.showTime.

	PLATZ FÜR DIE GROSSE ANIMATION (später): FuseFx.custom = function(opts) ... end setzen (z. B. aus einem eigenen
	Modul mit 3D-Modellen, Kamera, Partikeln). Ist FuseFx.custom gesetzt, spielt FuseFx.play nur sie; sie muss am
	Ende opts.onDone() aufrufen. Fehler darin fallen auf die einfache Fassung zurück.

	    FuseFx.play({
	        parent = panel.holder,          -- Ebene liegt über der ganzen Tafel
	        width = panel.size().X,         -- virtuelle Breite der Tafel (für die Umrechnung der Startpunkte)
	        fromA = cardA.button, fromB = cardB.button,   -- Startpunkte (GuiObjects, optional)
	        itemA = {...}, itemB = {...},   -- Kit.card-Items der Eltern
	        hybrid = { dinoId, name, rarity, level, variant },
	        firstTime = true, newLexiconEntry = true,
	        onDone = function() end,
	    })

	Nur Anzeige: die Fusion selbst hat der Server schon gemacht (Lab.Fuse / Lab.Fused).
	Standbild ohne Studio: tools/uiview/neu/screens_rebirth.py (fuser_fusion).
]]

local TweenService = game:GetService("TweenService")

local UIStyle = script.Parent.Parent.Parent
local Kit = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Theme = require(UIStyle:WaitForChild("Theme") :: ModuleScript)

local FuseFx = {}

-- Offene Werte (Sekunden, virtuelle Pixel). STUDIO-TEST: Länge und Gefühl in Studio anpassen.
FuseFx.Settings = {
	dimTime = 0.2,
	dimTransparency = 0.2,
	moveTime = 0.45,
	spin = 14, -- Grad, um die sich die Eltern beim Flug drehen
	flashTime = 0.28,
	popTime = 0.45,
	showTime = 2.6,
	skipAfter = 0.7,
	card = Vector2.new(168, 206),
	cardCompact = Vector2.new(116, 142),
	newText = "Neu im Lexikon!",
	firstText = "Neuer Hybrid entdeckt!",
	tapText = "Tippen zum Weiter",
}

--- Haken für die grosse Animation (siehe oben). nil = einfache Fassung.
FuseFx.custom = nil :: ((opts: { [string]: any }) -> ())?

local function tween(obj: Instance, time: number, props: { [string]: any }, style: Enum.EasingStyle?, dir: Enum.EasingDirection?)
	local t = TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	t:Play()
	return t
end

--- Einfache Fassung.
function FuseFx.simple(opts: { [string]: any })
	local S = FuseFx.Settings
	local compact = Kit.isCompact()
	local cardSize = if compact then S.cardCompact else S.card
	local parent: GuiObject = opts.parent
	local layer = Kit.new("TextButton", {
		Name = "FuseFx",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.dim,
		BackgroundTransparency = 1,
		ZIndex = 50,
		textStroke = false,
		corner = Theme.corner.panel,
	}, parent)
	layer:SetAttribute("AutoClickSound", false)
	tween(layer, S.dimTime, { BackgroundTransparency = S.dimTransparency })

	-- Umrechnung Bildschirm-Pixel -> virtuelle Pixel der Tafel
	local width = tonumber(opts.width) or 0
	local k = if width > 0 and layer.AbsoluteSize.X > 0 then layer.AbsoluteSize.X / width else 1
	local function startOf(source: GuiObject?): UDim2
		if source and source:IsDescendantOf(game) and k > 0 then
			local center = source.AbsolutePosition + source.AbsoluteSize / 2 - layer.AbsolutePosition
			return UDim2.fromOffset(center.X / k, center.Y / k)
		end
		return UDim2.fromScale(0.3, 0.5)
	end

	-- Eltern fliegen zusammen
	local ghosts = {}
	for i, spec in { { item = opts.itemA, from = opts.fromA }, { item = opts.itemB, from = opts.fromB } } do
		if type(spec.item) == "table" then
			local size = if spec.from then spec.from.AbsoluteSize / k else Vector2.new(100, 124)
			local holder = Kit.new("Frame", {
				Name = "Ghost" .. i,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = startOf(spec.from),
				Size = UDim2.fromOffset(size.X, size.Y),
				ZIndex = 51,
			}, layer)
			local card = Kit.card({ parent = holder, size = size, item = spec.item })
			card.button.Active = false
			local scale = Instance.new("UIScale")
			scale.Parent = holder
			tween(holder, S.moveTime, {
				Position = UDim2.fromScale(0.5, 0.5),
				Rotation = if i == 1 then S.spin else -S.spin,
			}, Enum.EasingStyle.Back, Enum.EasingDirection.In)
			tween(scale, S.moveTime, { Scale = 0.35 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			table.insert(ghosts, holder)
		end
	end

	local flash = Kit.new("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 1,
		ZIndex = 60,
		corner = Theme.corner.panel,
	}, layer)

	local alive = true
	local startedAt = os.clock()
	local function finish()
		if not alive then
			return
		end
		alive = false
		tween(layer, 0.18, { BackgroundTransparency = 1 })
		for _, child in layer:GetChildren() do
			if child:IsA("GuiObject") then
				child.Visible = false
			end
		end
		task.delay(0.2, function()
			layer:Destroy()
		end)
		if type(opts.onDone) == "function" then
			task.spawn(opts.onDone)
		end
	end
	layer.Activated:Connect(function()
		if os.clock() - startedAt >= S.skipAfter then
			finish()
		end
	end)

	task.delay(S.moveTime, function()
		if not alive then
			return
		end
		for _, g in ghosts do
			g:Destroy()
		end
		tween(flash, S.flashTime * 0.4, { BackgroundTransparency = 0.15 })
		task.wait(S.flashTime * 0.4)
		if not alive then
			return
		end
		tween(flash, S.flashTime * 0.6, { BackgroundTransparency = 1 })
		-- Hybrid-Karte
		local hybrid = if type(opts.hybrid) == "table" then opts.hybrid else {}
		local holder = Kit.new("Frame", {
			Name = "Result",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.52),
			Size = UDim2.fromOffset(cardSize.X, cardSize.Y),
			ZIndex = 52,
		}, layer)
		local card = Kit.card({
			parent = holder,
			size = cardSize,
			item = {
				uid = "fused",
				dinoId = hybrid.dinoId,
				name = hybrid.name,
				rarity = hybrid.rarity,
				variant = hybrid.variant or "None",
				level = hybrid.level,
				rays = true,
			},
		})
		card.button.Active = false
		Kit.fx.pop(holder, 0.2, S.popTime)
		Kit.sound("claim")
		local nameLabel = Kit.text({
			Name = "Name",
			text = `{tostring(hybrid.name or "Hybrid")}!`,
			font = "title",
			size = if compact then Theme.textSize.large + 4 else Theme.textSize.title + 4,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.new(0.5, 0, 0.52, -cardSize.Y / 2 - 6),
			Size = UDim2.new(1, -20, 0, 44),
			ZIndex = 53,
		}, layer)
		Kit.fx.pop(nameLabel, 0.5, S.popTime)
		local note = if opts.newLexiconEntry == true then S.newText elseif opts.firstTime == true then S.firstText else nil
		local y = cardSize.Y / 2 + 8
		if note then
			Kit.text({
				Name = "Note",
				text = note,
				font = "title",
				size = if compact then Theme.textSize.body + 2 else Theme.textSize.large,
				color = Theme.colors.accent,
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.new(0.5, 0, 0.52, y),
				Size = UDim2.new(1, -20, 0, 28),
				ZIndex = 53,
			}, layer)
			y += 30
		end
		Kit.text({
			Name = "Tap",
			text = S.tapText,
			size = Theme.textSize.small,
			color = Theme.colors.textDim,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0.52, y),
			Size = UDim2.new(1, -20, 0, 18),
			ZIndex = 53,
		}, layer)
		task.delay(S.showTime, finish)
	end)
end

--- Spielt die Fusions-Animation (custom, falls gesetzt; sonst die einfache Fassung).
function FuseFx.play(opts: { [string]: any })
	local custom = FuseFx.custom
	if type(custom) == "function" then
		local ok, err = pcall(custom, opts)
		if ok then
			return
		end
		warn(`[FuseFx] grosse Animation fehlgeschlagen, einfache Fassung: {err}`)
	end
	FuseFx.simple(opts)
end

return FuseFx
