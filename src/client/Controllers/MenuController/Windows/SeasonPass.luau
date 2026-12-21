--!nonstrict
-- Saison-Pass: feste Spuren, waagerechte Stufen und ein gemeinsamer XP-Balken.
-- Server-Aktionen für Stufen und Käufe bleiben unabhängig von der Darstellung.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Client = script.Parent.Parent.Parent.Parent
local UIStyle = Client:WaitForChild("UIStyle")
local UI = require(UIStyle:WaitForChild("Kit") :: ModuleScript)
local Parts = require(UIStyle:WaitForChild("Screens"):WaitForChild("Store"):WaitForChild("Parts") :: ModuleScript)
local Style = UI.Theme

local SETTINGS = {
	windowWidth = 780,
	windowHeight = 500,
	premiumKey = "SeasonPassPremium",
	skipKey = "SeasonPassSkip",
	vipKey = "VipLounge",
	tickSeconds = 1,
	eggViewMargin = 260,
}

local COLORS = {
	goldBright = Color3.fromRGB(255, 227, 86),
	white = Style.colors.white,
	ink = Style.colors.outline,
	hero = { top = Color3.fromRGB(77, 227, 248), bottom = Color3.fromRGB(46, 91, 219) },
	premium = { top = Color3.fromRGB(255, 239, 101), bottom = Color3.fromRGB(255, 151, 22) },
	free = { top = Color3.fromRGB(83, 221, 255), bottom = Color3.fromRGB(40, 112, 240) },
	vip = { top = Color3.fromRGB(227, 122, 255), bottom = Color3.fromRGB(137, 64, 224) },
}

--- Belohnungs-Art -> Icon (Config/UiIcons).
local REWARD_LOOKS = {
	Currency = { icon = "currency" },
	LuckPotion = { icon = "luckPotion" },
	PotionTime = { icon = "luckPotion" }, -- 19.12.2026: Glückstrank überall gleiches Bild
	PassEgg = { icon = "egg" },
	Pack = { icon = "egg" },
	Trophy = { icon = "trophy" },
	InventorySlots = { icon = "inventory" },
}

local SOURCE_TEXT = {
	purchase = "Premium active",
	vip = "Premium through VIP",
	session = "Premium (Sitzung)",
}

--- Vorschau-Modell eines Pass-Eis (Vertrag EggModel.buildPassEgg). nil = noch nicht da (Ersatz-Icon).
local eggModelModule: any = nil
local function buildPassEgg(kind: string, eggId: string?): Model?
	if eggModelModule == nil then
		local modules = ReplicatedStorage:FindFirstChild("Shared") and ReplicatedStorage.Shared:FindFirstChild("Modules")
		local module = modules and modules:FindFirstChild("EggModel")
		if module == nil then
			return nil
		end
		local ok, result = pcall(require, module)
		if not ok or type(result) ~= "table" then
			return nil
		end
		eggModelModule = result
	end
	if type(eggModelModule.buildPassEgg) ~= "function" then
		return nil
	end
	local ok, model = pcall(eggModelModule.buildPassEgg, kind, eggId)
	if ok and typeof(model) == "Instance" and model:IsA("Model") then
		return model
	end
	return nil
end

local function caption(parent, name, text, position, size, color, align)
	return UI.text({
		Name = name,
		text = text,
		font = "title",
		color = color or COLORS.white,
		align = align or "Center",
		Position = position,
		Size = size,
		TextScaled = true,
		textStroke = 1.8,
		ZIndex = 9,
	}, parent)
end

-- Ein Lichtsaum pro Kachel. Die Spuren verwenden durchgehend dieselben zwei Farben.
local function tile(parent, name, color, position, size, border)
	local box = UI.new("Frame", {
		Name = name,
		Position = position,
		Size = size,
		BackgroundColor3 = COLORS.white,
		gradient = color,
		corner = 9,
		stroke = { color = border or COLORS.ink, thickness = 2 },
		ZIndex = 4,
	}, parent)
	UI.studs(box, 100, 100, 0.75, 1, 9)
	UI.new("Frame", {
		Name = "Highlight",
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		corner = 7,
		stroke = { color = COLORS.white, thickness = 1.4, transparency = 0.53 },
		ZIndex = 2,
	}, box)
	return box
end

return function(ctx)
	local Kit = ctx.Kit
	local State = ctx.State
	local Remotes = ctx.Remotes
	local Util = ctx.Util
	local tickToken = 0
	local claiming = false
	local handle = {}
	local eggSlots: { any } = {}

	local panel = UI.panel({
		name = "SeasonPass",
		title = "SEASON PASS",
		icon = "season",
		family = "season",
		infoIcon = "timer",
		size = Vector2.new(SETTINGS.windowWidth, SETTINGS.windowHeight),
		onClose = function()
			tickToken += 1
		end,
	})
	local content = UI.new("Frame", { Name = "PassContent", ZIndex = 4 }, panel.body)
	local fit = UI.new("UIScale", { Name = "Fit" }, content)
	local side = UI.new("Frame", {
		Name = "SeasonCard",
		BackgroundColor3 = COLORS.white,
		corner = 12,
		stroke = { color = COLORS.ink, thickness = 3 },
		gradient = COLORS.hero,
		ZIndex = 4,
	}, content)
	local summary = UI.new("Frame", { Name = "Summary", ZIndex = 4 }, content)
	local tray = UI.new("Frame", {
		Name = "Rewards",
		BackgroundColor3 = (Style.colors.seasonBottom or Style.colors.field):Lerp(COLORS.ink, 0.38),
		corner = 12,
		stroke = { color = COLORS.ink, thickness = 2 },
		ZIndex = 4,
	}, content)
	local lanes = UI.new("Frame", { Name = "Tracks", ZIndex = 5 }, tray)
	local scroll: ScrollingFrame = UI.new("ScrollingFrame", {
		Name = "Tiers",
		ScrollingDirection = Enum.ScrollingDirection.X,
		ScrollBarThickness = 5,
		ScrollBarImageColor3 = COLORS.goldBright,
		ZIndex = 4,
	}, tray)

	local function compact(): boolean
		return panel.compact()
	end

	-- Alle Breiten und Höhen in den virtuellen Pixeln des Kits bestimmen.
	local sideWidth, bodyHeight, step, columnWidth, cellHeight, laneWidth, nodeHeight
	local function layout()
		local c = compact()
		local bodySize = panel.body.Size
		local panelSize = panel.size()
		local height = math.max(1, panelSize.Y * bodySize.Y.Scale + bodySize.Y.Offset)
		local width = math.max(1, panelSize.X * bodySize.X.Scale + bodySize.X.Offset)
		-- Bei sehr kleinen Fenstern Platz für beide Spuren und ihre Abholknöpfe sichern.
		fit.Scale = math.min(1, width / 570, height / 250)
		content.Size = UDim2.fromScale(1 / fit.Scale, 1 / fit.Scale)
		bodyHeight = math.floor(height / fit.Scale + 0.5)
		width = math.floor(width / fit.Scale)
		sideWidth = if c then 152 else math.clamp(math.floor(width * 0.24), 190, 228)
		local right = sideWidth + (if c then 10 else 14)
		local header = if c then 49 else 69
		local margin = if c then 6 else 9
		local gap = if c then 6 else 8
		laneWidth = if c then 62 else math.clamp(math.floor(width * 0.102), 77, 96)
		nodeHeight = if c then 19 else 31
		local offset = margin + laneWidth + gap - 3
		local contentWidth = width - right - offset - margin - 3
		local columns = math.max(1, math.floor((contentWidth + gap) / (if c then 92 else 116)))
		step = math.floor((contentWidth + gap) / columns)
		columnWidth = step - gap
		cellHeight = math.floor((bodyHeight - header - nodeHeight - 2 * gap - margin - 12) / 2)
		side.Size = UDim2.new(0, sideWidth, 1, 0)
		summary.Position = UDim2.fromOffset(right, 0)
		summary.Size = UDim2.new(1, -right, 0, header - 6)
		tray.Position = UDim2.fromOffset(right, header)
		tray.Size = UDim2.new(1, -right, 1, -header)
		lanes.Position = UDim2.fromOffset(margin, margin)
		lanes.Size = UDim2.new(0, laneWidth, 1, -margin)
		scroll.Position = UDim2.fromOffset(offset, margin)
		scroll.Size = UDim2.new(1, -(offset + margin - 3), 1, -(margin + 3))
	end

	local function offerFor(key: string, fallback: any)
		local offer = { key = key, showsOdds = true }
		local status = State.get("monetization")
		if status then
			for _, list in { status.products or {}, status.gamepasses or {} } do
				for _, entry in list do
					if entry.key == key then
						offer = table.clone(entry)
						break
					end
				end
			end
		end
		if type(fallback) == "table" then
			offer.priceRobux = offer.priceRobux or fallback.priceRobux
			offer.displayName = offer.displayName or fallback.displayName
			if fallback.available == false then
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
		return (pcall(UI.reward, { title = "SEASON PASS!", icon = "season", texts = texts }))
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
				local text = if type(reward) == "table" and reward.text then reward.text else "Reward claimed."
				-- Ei: die Enthüllung (Draw.Result) zeigt das Ergebnis, kein zweites Fenster
				if response.grantedAs ~= "egg" and not showRewards({ text }) then
					Kit.toast(`Abgeholt: {text}`, "success")
				end
			else
				Kit.toast(Util.messageOf(response, "The reward can't be claimed right now."), "warning")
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
			if ok and type(response) == "table" and type(response.claimed) == "table" then
				local texts: { string } = {}
				local eggs = 0
				for _, entry in response.claimed do
					local reward = if type(entry) == "table" then entry.reward else nil
					if type(entry) == "table" and entry.grantedAs == "egg" then
						eggs += 1
					elseif type(reward) == "table" and type(reward.text) == "string" then
						table.insert(texts, reward.text)
					end
				end
				if #texts > 0 then
					if not showRewards(texts) then
						Kit.toast(`{#texts} rewards claimed.`, "success")
					end
				elseif eggs == 0 then
					Kit.toast(Util.messageOf(response, "There is nothing to claim."), "info")
				end
				if (tonumber(response.blockedFull) or 0) > 0 then
					Kit.toast("Inventory full: some eggs are still waiting. Make space and claim them.", "warning")
				end
			else
				Kit.toast(Util.messageOf(response, "Claiming is not possible right now."), "warning")
			end
			State.refreshSeason()
		end)
	end

	---------------------------------------------------------------------------
	-- Effekte (nur solange das Fenster offen ist)
	---------------------------------------------------------------------------

	--- Feine Gold-Partikel: kleine, weich leuchtende Punkte steigen langsam auf, schwanken, glimmen und verblassen.
	local function addGoldDust(parent: GuiObject, count: number, zIndex: number)
		local golds = { Color3.fromRGB(255, 236, 160), Color3.fromRGB(255, 208, 80), Color3.fromRGB(255, 246, 214) }
		for i = 1, count do
			local dot: Frame = UI.new("Frame", {
				Name = "GoldDust",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(2, 2),
				BackgroundColor3 = golds[(i % #golds) + 1],
				BackgroundTransparency = 1,
				ZIndex = zIndex,
				corner = 999,
			}, parent)
			dot.BorderSizePixel = 0
			local halo = Instance.new("UIStroke")
			halo.Color = COLORS.goldBright
			halo.Thickness = 1
			halo.Transparency = 1
			halo.Parent = dot
			task.spawn(function()
				task.wait(i * 0.13)
				while dot.Parent ~= nil and panel.isOpen() do
					local x = math.random(8, 92) / 100
					local y = math.random(35, 80) / 100
					local px = math.random(2, 3)
					local life = math.random(140, 240) / 100
					dot.Position = UDim2.fromScale(x, y)
					dot.Size = UDim2.fromOffset(px, px)
					local fadeIn = TweenInfo.new(life * 0.25, Enum.EasingStyle.Sine, Enum.EasingDirection.Out)
					TweenService:Create(dot, fadeIn, { BackgroundTransparency = 0.05 }):Play()
					TweenService:Create(halo, fadeIn, { Transparency = 0.55 }):Play()
					local drift = TweenService:Create(dot, TweenInfo.new(life, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
						Position = UDim2.fromScale(x + math.random(-6, 6) / 100, y - math.random(25, 40) / 100),
					})
					drift:Play()
					task.wait(life * 0.55)
					if dot.Parent == nil then
						break
					end
					local fadeOut = TweenInfo.new(life * 0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.In)
					TweenService:Create(dot, fadeOut, { BackgroundTransparency = 1, Size = UDim2.fromOffset(1, 1) }):Play()
					TweenService:Create(halo, fadeOut, { Transparency = 1 }):Play()
					drift.Completed:Wait()
					task.wait(math.random(0, 40) / 100)
				end
			end)
		end
	end

	--- Sanftes Pulsieren (UIScale), endlos bis das Objekt weg ist.
	local function addPulse(target: GuiObject, amount: number, seconds: number)
		local scale = Instance.new("UIScale")
		scale.Parent = target
		TweenService:Create(scale, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
			Scale = 1 + amount,
		}):Play()
		return scale
	end

	--- Glanz, der über den XP-Balken wandert.
	local function addShine(parent: Frame, zIndex: number)
		local shine = UI.new("Frame", {
			Name = "Shine",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = COLORS.white,
			BackgroundTransparency = 0,
			ZIndex = zIndex,
			corner = 999,
		}, parent)
		shine.BorderSizePixel = 0
		local gradient = Instance.new("UIGradient")
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.42, 1),
			NumberSequenceKeypoint.new(0.5, 0.45),
			NumberSequenceKeypoint.new(0.58, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
		gradient.Rotation = 20
		gradient.Offset = Vector2.new(-1, 0)
		gradient.Parent = shine
		TweenService:Create(gradient, TweenInfo.new(1.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, false, 1.2), {
			Offset = Vector2.new(1, 0),
		}):Play()
	end

	---------------------------------------------------------------------------
	-- 3D-Vorschau-Eier (nur sichtbare Felder, verzögert)
	---------------------------------------------------------------------------
	local function mountEgg(slot)
		slot.done = true
		local holder: Frame = slot.holder
		if holder.Parent == nil then
			return
		end
		local model = buildPassEgg(slot.kind, slot.eggId)
		if model == nil then
			return -- Ersatz-Icon bleibt
		end
		local viewport: ViewportFrame = UI.new("ViewportFrame", {
			Name = "Egg3D",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			ZIndex = holder.ZIndex + 1,
			Ambient = Color3.fromRGB(190, 186, 205),
			LightColor = Color3.fromRGB(255, 245, 222),
			LightDirection = Vector3.new(-0.47, -0.72, 0.6),
		}, holder)
		local camera = Instance.new("Camera")
		camera.FieldOfView = 30
		camera.Parent = viewport
		viewport.CurrentCamera = camera
		model:PivotTo(CFrame.identity)
		model.Parent = viewport
		local boxCFrame, boxSize = model:GetBoundingBox()
		local radius = math.max(boxSize.X, boxSize.Y, boxSize.Z) * 0.62
		local distance = radius / math.tan(math.rad(camera.FieldOfView / 2))
		local target = boxCFrame.Position
		camera.CFrame = CFrame.lookAt(target + Vector3.new(-0.35, 0.3, -1).Unit * distance, target)
		local fallback = holder:FindFirstChild("Fallback")
		if fallback then
			fallback:Destroy()
		end
	end

	local function updateEggViews()
		if not panel.isOpen() then
			return
		end
		local left = scroll.CanvasPosition.X - SETTINGS.eggViewMargin
		local right = scroll.CanvasPosition.X + scroll.AbsoluteSize.X + SETTINGS.eggViewMargin
		local origin = scroll.AbsolutePosition.X - scroll.CanvasPosition.X
		local budget = 6 -- pro Durchgang, damit das Öffnen flüssig bleibt
		for _, slot in eggSlots do
			if not slot.done and slot.holder.Parent ~= nil then
				local x = slot.holder.AbsolutePosition.X - origin
				if x >= left and x <= right then
					mountEgg(slot)
					budget -= 1
					if budget <= 0 then
						task.delay(0.05, updateEggViews)
						return
					end
				end
			end
		end
	end
	scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(updateEggViews)

	---------------------------------------------------------------------------
	-- Rendern
	---------------------------------------------------------------------------
	local function rewardImage(cell: Frame, reward, c: boolean, top: number, size: number)
		local holder: Frame = UI.new("Frame", {
			Name = "Image",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, top),
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = 1,
			ZIndex = 7,
		}, cell)
		local look = REWARD_LOOKS[reward.type] or { icon = "gift" }
		local icon = if reward.type == "PassEgg" and type(reward.icon) == "string" then reward.icon else look.icon
		if reward.type == "PotionTime" then
			local m = tonumber(reward.multiplier) or 2
			icon = if m >= 10 then "luckPotion10" elseif m >= 5 then "luckPotion5" else "luckPotion"
		end
		local fallback = UI.icon(icon, size, holder, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			ZIndex = 8,
		})
		if fallback then
			fallback.Name = "Fallback"
		end
		if reward.type == "PassEgg" and type(reward.eggKind) == "string" then
			table.insert(eggSlots, { holder = holder, kind = reward.eggKind, eggId = reward.eggId, done = false })
		end
		-- Menge als Abzeichen unten rechts (×2, ×3 …)
		local count = tonumber(reward.count)
		if count and count > 1 then
			local countLabel = UI.text({
				TextScaled = true,
				Name = "Count",
				text = `×{count}`,
				font = "title",
				size = if c then Style.textSize.small else Style.textSize.body,
				color = COLORS.white,
				AnchorPoint = Vector2.new(1, 1),
				Position = UDim2.new(1, 4, 1, 0),
				Size = UDim2.fromOffset(if c then 24 else 30, if c then 14 else 18),
				ZIndex = 10,
			}, holder)
			countLabel.TextOutline.Thickness = 2
		end
		return holder
	end

	--- 16.12.2026 (Wunsch des Nutzers): kurze, einheitliche Feld-Texte (Menge steht als ×-Abzeichen am Bild).
	local function shortText(reward, season): string
		local t = reward.type
		if t == "Currency" then
			-- Menge kommt vom Server (Drachenwelt: schon in Crystals)
			return `{Kit.fmt.int(tonumber(reward.amount) or 0)} fossils`
		elseif t == "LuckPotion" then
			return "Luck Potion"
		elseif t == "PotionTime" then
			return `{reward.multiplier or 2}× luck {math.floor((tonumber(reward.seconds) or 0) / 60)} min`
		elseif t == "PassEgg" then
			-- 16.12.2026 (Wunsch des Nutzers): Name des höchsten freigeschalteten Eis dieser Art
			-- (Server: DrawService.getPassEggPreview -> reward.eggName); sonst Name der Ei-Art
			if type(reward.eggName) == "string" and reward.eggName ~= "" then
				return reward.eggName
			end
			local kinds = season.eggKinds or {}
			local look = kinds[reward.eggKind]
			return if type(look) == "table" and type(look.name) == "string" then look.name else "Egg"
		end
		return reward.text or "Reward"
	end

	--- 16.12.2026 (Wunsch des Nutzers): "krasse" Belohnungen bekommen Goldrand und Gold-Partikel.
	local function isEpic(reward): boolean
		if type(reward) ~= "table" then
			return false
		end
		local t = reward.type
		if t == "PassEgg" then
			return reward.eggKind == "Premium" or reward.eggKind == "Hybrid" or (tonumber(reward.count) or 1) >= 3
		elseif t == "PotionTime" then
			return (tonumber(reward.multiplier) or 0) >= 10
		elseif t == "Currency" then
			return (tonumber(reward.amount) or 0) >= 700
		end
		return false
	end

	local function addEpicFx(cell: Frame)
		local border = cell:FindFirstChildOfClass("UIStroke")
		if border then
			border.Color = COLORS.goldBright
		end
		addGoldDust(cell, 4, 5)
	end

	local function rewardCell(parent, season, data, track, y)
		local c = compact()
		local premium = track == "premium"
		local reward, tier = data[track], data.tier
		local claimed = Util.hasClaimed(if premium then season.claimedPremium else season.claimedFree, tier)
		local ready = tier <= (season.tier or 0) and not claimed and reward ~= nil and (not premium or season.premium)
		local cell = tile(parent, if premium then "Premium" else "Free", COLORS[track],
			UDim2.fromOffset(0, y), UDim2.fromOffset(columnWidth, cellHeight), if ready then Style.colors.check else COLORS.ink)
		if reward == nil then
			caption(cell, "Empty", "–", UDim2.fromScale(0, 0.4), UDim2.fromScale(1, 0.2))
			return
		end
		-- Bild, Name und optionaler Abholknopf teilen sich die tatsächliche Höhe.
		local name = shortText(reward, season)
		local long = (utf8.len(name) or #name) > (if c then 12 else 14)
		if long then
			name = name:gsub("%-Ei$", "-\nEi")
		end
		local labelH = if long then (if c then 21 else 34) else (if c then 14 else 21)
		local buttonH = if c then 22 else 31
		local labelY = cellHeight - labelH - (if ready then buttonH + 8 else (if c then 6 else 10))
		local size = math.min(columnWidth - 18, labelY - 4)
		local top = math.max(1, math.floor((labelY - size) / 2))
		local holder = rewardImage(cell, reward, c, top, size)
		caption(cell, "Reward", name, UDim2.fromOffset(4, labelY), UDim2.new(1, -8, 0, labelH))
		if claimed then
			UI.new("Frame", {
				Name = "Done",
				BackgroundColor3 = COLORS.ink,
				BackgroundTransparency = 0.57,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 10,
				corner = 9,
			}, cell)
		elseif isEpic(reward) then
			addEpicFx(cell)
		end
		if ready then
			UI.button({
				name = "Claim",
				text = "Claim",
				color = "confirm",
				size = Vector2.new(columnWidth - 12, buttonH),
				anchor = Vector2.new(0.5, 1),
				position = UDim2.new(0.5, 0, 1, -5),
				parent = cell,
				zIndex = 11,
				sound = "claim",
				textSize = if c then 12 else 15,
				onClick = function()
					claim(track, tier)
				end,
			})
			-- Auf kurzen Bildschirmen auch das Bild selbst als Tippfläche nutzen.
			if c then
				local tap = UI.new("TextButton", {
					Name = "ClaimImage",
					Size = UDim2.new(1, 0, 1, -buttonH - 5),
					textStroke = false,
					ZIndex = 10,
				}, cell)
				tap.Activated:Connect(function()
					UI.sound("claim")
					claim(track, tier)
				end)
			end
			TweenService:Create(holder, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
				Position = UDim2.new(0.5, 0, 0, top - 3),
			}):Play()
		else
			UI.icon(if claimed then "check" else "lock", if c then 16 else 22, cell, {
				Name = if claimed then "Claimed" else "Locked",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -3, 0, 3),
				ZIndex = 11,
			})
		end
	end

	local function tierNumber(column, season, tier)
		local reached = season.tier or 0
		local nextTier = tier == reached + 1
		local color = if nextTier then COLORS.premium elseif tier <= reached then Style.buttons.confirm else nil
		local badge = UI.new("Frame", {
			Name = "Tier",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(0.5, 0),
			Size = UDim2.new(0.63, 0, 0, nodeHeight),
			BackgroundColor3 = if color then COLORS.white else COLORS.ink,
			gradient = color,
			corner = 7,
			stroke = if color then { color = COLORS.ink, thickness = 2 } else nil,
			ZIndex = 5,
		}, column)
		caption(badge, "Number", tostring(tier), UDim2.fromOffset(0, 2), UDim2.new(1, 0, 1, -4))
	end

	local function trackHeader(season, top, bottom)
		UI.clear(lanes)
		local c = compact()
		caption(lanes, "Level", "STUFE", UDim2.fromOffset(0, 3), UDim2.new(1, 0, 0, nodeHeight - 6), COLORS.goldBright)
		local function sign(track, text, icon, y)
			local box = tile(lanes, track, COLORS[track], UDim2.fromOffset(0, y), UDim2.fromOffset(laneWidth, cellHeight))
			local size = math.min(laneWidth - 12, math.floor(cellHeight * 0.5))
			UI.icon(icon, size, box, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, -9),
				ZIndex = 7,
			})
			caption(box, "Label", text, UDim2.new(0, 3, 0.5, math.floor(size / 2) - 5),
				UDim2.new(1, -6, 0, if c then 13 else 17))
			return box
		end
		local premium = sign("premium", "PREMIUM", "crown", top)
		if season.premium then
			addGoldDust(premium, 4, 6)
		end
		sign("free", "FREE", "gift", bottom)
	end

	local function renderSide(season)
		UI.clear(side)
		local c = compact()
		local info = season.season or {}
		local atMax = (season.tier or 0) >= (season.tierCount or 50)
		local showVip = season.premiumSource ~= "vip"
		local canPurchase = not season.premium or season.premiumSource == "session"
		local pad = if c then 8 else 11
		local width = sideWidth - 2 * pad
		local gap = if c then 7 else 10
		local height = if c then 38 else 49
		local y = bodyHeight - pad
		UI.studs(side, sideWidth, bodyHeight, 0.67, 1, 12)
		UI.new("Frame", {
			Name = "Rim",
			Position = UDim2.fromOffset(2, 2),
			Size = UDim2.new(1, -4, 1, -4),
			corner = 10,
			stroke = { color = COLORS.white, thickness = 2, transparency = 0.25 },
			ZIndex = 3,
		}, side)

		-- Die Kaufzeilen wachsen von unten. Bei Sitzungs-Premium bleibt der Saisonkauf möglich.
		local function purchase(name, title, icon, colors, key, fallback)
			local offer = offerFor(key, fallback)
			local price = tonumber(offer.priceRobux)
			y -= height
			local button = UI.button({
				name = name,
				text = "",
				color = colors,
				size = Vector2.new(width, height),
				position = UDim2.fromOffset(pad, y),
				parent = side,
				zIndex = 7,
				onClick = function()
					ctx.purchase.buy(offer)
				end,
			})
			local tileBody = button.body
			local iconSize = if c then 23 else 31
			local slot = iconSize + 10
			local priceW = 0
			if price and price > 0 then
				priceW = if c then 44 else 55
				local p = UI.new("Frame", {
					Name = "Cost",
					Position = UDim2.new(1, -priceW - 4, 0.5, 0),
					AnchorPoint = Vector2.new(0, 0.5),
					Size = UDim2.fromOffset(priceW, if c then 22 else 27),
					BackgroundColor3 = COLORS.ink,
					BackgroundTransparency = 0.4,
					corner = 6,
					ZIndex = 12,
				}, tileBody)
				local s = if c then 13 else 17
				UI.icon("robux", s, p, {
					Position = UDim2.new(0, 3, 0.5, 0),
					AnchorPoint = Vector2.new(0, 0.5),
					ZIndex = 9,
				})
				caption(p, "Price", Parts.robux(price), UDim2.new(0, s + 4, 0.5, -s / 2),
					UDim2.new(1, -s - 7, 0, s))
			end
			UI.icon(icon, iconSize, tileBody, {
				Position = UDim2.new(0, 5, 0.5, 0),
				AnchorPoint = Vector2.new(0, 0.5),
				ZIndex = 12,
			})
			local h = if c then 15 else 19
			local text = caption(tileBody, "Action", title, UDim2.new(0, slot, 0.5, -h / 2),
				UDim2.new(1, -slot - priceW - 8, 0, h), COLORS.white, "Left")
			text.ZIndex = 12
			button.setEnabled(offer.available ~= false)
			y -= gap
		end
		if showVip then
			if not c then
				local bonus = math.floor((tonumber(season.vipXpBonus) or 0) * 100 + 0.5)
				y -= 32
				caption(side, "VipInfo", `Premium in every season\n+{bonus}% XP and more fossils`,
					UDim2.fromOffset(6, y), UDim2.new(1, -12, 0, 30))
				y -= 6
			end
			purchase("Vip", "VIP", "trophy", COLORS.vip, SETTINGS.vipKey, season.vipOffer)
		end
		if not atMax then
			purchase("Skip", "Tier +1", "skip", "robux", SETTINGS.skipKey, season.skipOffer)
		end
		if canPurchase then
			purchase("Premium", "Premium", "crown", COLORS.premium, SETTINGS.premiumKey, season.premiumOffer)
		end
		if season.premium then
			local h = if c then 22 else 32
			y -= h
			local status = UI.new("Frame", {
				Name = "PremiumActive",
				Position = UDim2.fromOffset(pad, y),
				Size = UDim2.fromOffset(width, h),
				BackgroundColor3 = COLORS.ink,
				BackgroundTransparency = 0.36,
				corner = 7,
				ZIndex = 7,
			}, side)
			caption(status, "Source", SOURCE_TEXT[season.premiumSource or "purchase"] or "Premium active",
				UDim2.fromOffset(4, 3), UDim2.new(1, -8, 1, -6), COLORS.goldBright)
			y -= gap
		end

		local titleH = if c then 22 else 31
		local monthH = if c then 14 else 18
		local titleY = if c then 7 else 11
		local top = titleY + titleH + monthH + 4
		local room = y - top
		local size = math.min(width - 6, math.floor(room * 0.95))
		if size > 24 then
			local center = top + room / 2
			local rays = UI.rays(side, false, 2)
			rays.Size = UDim2.fromOffset(width, math.min(width, room + 26))
			rays.Position = UDim2.new(0.5, 0, 0, center)
			local chest = UI.icon("chestGold", size, side, {
				Name = "SeasonTreasure",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, center),
				ZIndex = 5,
			})
			addPulse(chest, 0.035, 1.1)
			local sparkles = UI.new("Frame", {
				Name = "Sparkles",
				Position = UDim2.fromOffset(pad, top),
				Size = UDim2.fromOffset(width, room),
				ZIndex = 6,
			}, side)
			addGoldDust(sparkles, if c then 5 else 9, 6)
		end
		local title = caption(side, "Season", info.displayName or "Season", UDim2.fromOffset(6, titleY),
			UDim2.new(1, -12, 0, titleH), COLORS.goldBright)
		title.TextOutline.Thickness = if c then 2 else 2.7
		caption(side, "Month", info.monthName or "", UDim2.fromOffset(6, titleY + titleH + 2),
			UDim2.new(1, -12, 0, monthH))
	end

	local function renderSummary(season)
		UI.clear(summary)
		local c = compact()
		local tier, total = season.tier or 0, season.tierCount or 50
		local needed = season.xpForNextTier or 0
		local into = season.xpIntoTier or 0
		local starSize = if c then 40 else 55
		local buttonWidth = if c then 131 else 175
		local barHeight = if c then 20 else 30
		local barX = starSize + (if c then 6 else 10)
		local badge = UI.icon("star", starSize, summary, {
			Name = "Level",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.5),
			ZIndex = 5,
		})
		caption(badge, "LevelNumber", tostring(tier), UDim2.fromScale(0.25, 0.36), UDim2.fromScale(0.5, 0.36))
		local info = UI.new("Frame", {
			Name = "Experience",
			Position = UDim2.fromOffset(barX, if c then 2 else 4),
			Size = UDim2.new(1, -(barX + buttonWidth + (if c then 16 else 23)), 1, -4),
			ZIndex = 6,
		}, summary)
		local bar = UI.progress({
			parent = info,
			name = "XpBar",
			size = UDim2.new(1, 0, 0, barHeight),
			color = COLORS.premium,
			value = if tier >= total or needed <= 0 then 1 else into,
			max = if tier >= total or needed <= 0 then 1 else needed,
			text = if tier >= total then "MAX" else `{Kit.fmt.int(into)} / {Kit.fmt.int(needed)} XP`,
		})
		addShine(bar.frame, 3)
		local statsY = barHeight + (if c then 5 else 7)
		local statsH = if c then 13 else 17
		caption(info, "Tier", `Tier {tier}/{total}`, UDim2.fromOffset(0, statsY), UDim2.new(0.30, 0, 0, statsH),
			COLORS.goldBright, "Left")
		caption(info, "XpInfo", `Win +{season.xpPerWin or 50} XP · Loss +{season.xpPerLoss or 25} XP`,
			UDim2.new(0.31, 0, 0, statsY), UDim2.new(0.69, 0, 0, statsH), COLORS.white, "Right")
		local claimable = season.claimable or {}
		local count = (claimable.free or 0) + (if season.premium then claimable.premium or 0 else 0) + (claimable.pendingEggs or 0)
		local all = UI.button({
			name = "ClaimAll",
			text = "Claim all",
			icon = "gift",
			color = "confirm",
			size = Vector2.new(buttonWidth, if c then 38 else 49),
			position = UDim2.new(1, -4, 0.5, 0),
			anchor = Vector2.new(1, 0.5),
			parent = summary,
			zIndex = 7,
			sound = "claim",
			textSize = if c then 14 else 19,
			onClick = claimAll,
		})
		all.setEnabled(count > 0)
		all.setBadge(count)
	end

	local function updateCountdown()
		local season = State.get("season")
		if not season or not season.season then
			panel.setInfo("")
			return
		end
		local remaining = Util.secondsUntil(season.season.endsAt)
		panel.setInfo(if remaining > 0 then `{Kit.fmt.longDuration(remaining)} left` else "Ends soon")
	end

	local function render(scrollToCurrent: boolean?)
		local season = State.get("season")
		local oldPosition = scroll.CanvasPosition
		local firstLoad = side:FindFirstChild("Loading") ~= nil
		UI.clear(scroll)
		table.clear(eggSlots)
		updateCountdown()
		if season == nil then
			UI.clear(summary)
			UI.clear(lanes)
			UI.clear(side)
			caption(side, "Loading", "Loading pass …", UDim2.fromScale(0.04, 0.45), UDim2.fromScale(0.92, 0.1))
			return
		end
		renderSide(season)
		renderSummary(season)
		local gap = step - columnWidth
		local top = nodeHeight + gap
		local bottom = top + cellHeight + gap
		trackHeader(season, top, bottom)
		local tiers = season.tiers or {}
		scroll.CanvasSize = UDim2.fromOffset(math.max(0, 6 + #tiers * step - gap), 0)
		for index, tierData in tiers do
			local column: Frame = UI.new("Frame", {
				Name = "Tier" .. tierData.tier,
				Position = UDim2.fromOffset(3 + (index - 1) * step, 0),
				Size = UDim2.fromOffset(columnWidth, bottom + cellHeight),
				LayoutOrder = index,
				ZIndex = 5,
			}, scroll)
			tierNumber(column, season, tierData.tier)
			rewardCell(column, season, tierData, "premium", top)
			rewardCell(column, season, tierData, "free", bottom)
		end
		-- Eine Stufe zurück als Kontext. CanvasPosition verwendet Bildschirmpixel.
		local tier = season.tier or 0
		if scrollToCurrent or firstLoad then
			scroll.CanvasPosition = Vector2.new(if tier <= 3 then 0 else (tier - 2) * step * UI.getScale() * fit.Scale, 0)
		else
			scroll.CanvasPosition = oldPosition
		end
		task.defer(updateEggViews)
		-- 19.12.2026: echte Modelle der Pass-Eier schon laden, damit die Öffnungs-Show sie sofort zeigen kann
		if eggModelModule == nil then
			buildPassEgg("Coin") -- lädt eggModelModule
		end
		if eggModelModule ~= nil and type(eggModelModule.preload) == "function" then
			local seen: { [string]: boolean } = {}
			for _, slot in eggSlots do
				if type(slot.eggId) == "string" and not seen[slot.eggId] then
					seen[slot.eggId] = true
					pcall(eggModelModule.preload, slot.eggId)
				end
			end
		end
	end

	local lastSize, lastBody = panel.size(), panel.body.Size
	panel.onResize(function(size)
		if size == lastSize and lastBody == panel.body.Size then
			return
		end
		lastSize, lastBody = size, panel.body.Size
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
