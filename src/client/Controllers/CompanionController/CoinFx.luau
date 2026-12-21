--!strict
-- Ein Schild pro Begleiter. Die Gutschrift ersetzt kurz die Rate an derselben
-- Stelle. Nur Offline-Einkommen und Zahlungen ohne sichtbare Pets schweben frei.
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local TextService = game:GetService("TextService")
local Style = require(script.Parent.Parent.Parent:WaitForChild("UIStyle"):WaitForChild("Theme") :: ModuleScript)
local Icons = require(game:GetService("ReplicatedStorage").Shared.Config.UiIcons)
local CoinFx = {}
local ink = Style.colors.outline
local gold = Style.colors.coins
local white = Style.colors.white
local font = Style.fonts.text
local settings: any = {}
local WIDTH = 194

function CoinFx.configure(income: any)
	settings = income or {}
end

local function stroke(obj: Instance, thickness: number): UIStroke
	local edge = Instance.new("UIStroke")
	edge.Color = ink
	edge.Thickness = thickness
	edge.Parent = obj
	return edge
end

local function label(parent: Instance, name: string, size: number, color: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = name
	t.BackgroundTransparency = 1
	t.Font = font
	t.TextSize = size
	t.TextColor3 = color
	t.Text = ""
	t.Size = UDim2.new(1, 0, 0, size + 4)
	stroke(t, size * Style.textStroke.factor)
	t.Parent = parent
	return t
end

local function measure(text: string, size: number): number
	return math.ceil(TextService:GetTextSize(text, size, font, Vector2.new(2000, 80)).X)
end

-- Dasselbe Symbol wie im HUD. Ersatz für Orte ohne Icon-Asset.
local function coin(row: Frame)
	local asset = Icons.assetIds and Icons.assetIds.coins
	if asset and asset ~= "" then
		local image = Instance.new("ImageLabel")
		image.Name = "Coin"
		image.AnchorPoint = Vector2.new(0, .5)
		image.Position = UDim2.fromScale(0,.5)
		image.Size = UDim2.fromOffset(18,18)
		image.BackgroundTransparency = 1
		image.Image = asset
		image.Parent = row
		return
	end
	local function disk(parent: Frame, size: number, color: Color3): Frame
		local f = Instance.new("Frame")
		f.Name = "Coin"
		f.AnchorPoint = Vector2.new(.5, .5)
		f.Position = UDim2.fromScale(.5, .5)
		f.Size = UDim2.fromOffset(size, size)
		f.BackgroundColor3 = color
		f.BorderSizePixel = 0
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(.5, 0)
		corner.Parent = f
		f.Parent = parent
		return f
	end
	local rim = disk(row, 14, gold)
	rim.Position = UDim2.new(0, 8, .5, 0)
	stroke(rim, 1.8)
	local inner = disk(rim, 10, Color3.fromRGB(247, 148, 17))
	local shine = disk(inner, 4, gold)
	shine.Size = UDim2.fromOffset(3, 7)
	shine.Rotation = 15
end

type Plate = {
	gui: BillboardGui, fit: UIScale, name: TextLabel, detail: TextLabel, row: Frame, amount: TextLabel,
	scale: UIScale, rate: string?, paused: boolean, token: number, width: number,
}
local plates: { [Model]: Plate } = {}

--- 21.12.2026: Bild der Währung an allen Schildern neu setzen (Drachenwelt betreten/verlassen).
function CoinFx.refreshIcons()
	for _, p in plates do
		local image = p.row:FindFirstChild("Coin")
		if image and image:IsA("ImageLabel") then
			image.Image = Icons.assetIds.coins
		end
	end
end

function CoinFx.clear(model: Model)
	local p = plates[model]
	if p then
		plates[model] = nil
		p.gui:Destroy()
	end
end

local function makePlate(model: Model): Plate
	local gui = Instance.new("BillboardGui")
	gui.Name = "CompanionLabel"
	gui.Adornee = model.PrimaryPart
	gui.Active = false
	gui.LightInfluence = 0
	gui.ClipsDescendants = false
	gui.SizeOffset = Vector2.new(0, .5)
	gui.MaxDistance = settings.rateLabelMaxDistance or 60
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.BackgroundTransparency = 1
	content.AnchorPoint = Vector2.new(.5, 0)
	content.Position = UDim2.fromScale(.5, 0)
	content.Size = UDim2.fromOffset(WIDTH,65)
	content.Parent = gui
	local fit = Instance.new("UIScale")
	fit.Parent = content
	local name = label(content, "Dino", 19, white)
	name.TextScaled = true
	name.TextTruncate = Enum.TextTruncate.AtEnd
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = 19
	cap.Parent = name
	local detail = label(content, "Info", 14, white)
	detail.RichText = true
	detail.Position = UDim2.fromOffset(0, 23)
	local row = Instance.new("Frame")
	row.Name = "Income"
	row.BackgroundTransparency = 1
	row.AnchorPoint = Vector2.new(.5, .5)
	row.Visible = false
	row.Parent = content
	local scale = Instance.new("UIScale")
	scale.Parent = row
	coin(row)
	local amount = label(row, "Amount", 16, gold)
	amount.Position = UDim2.fromOffset(20, 0)
	amount.Size = UDim2.new(1, -20, 1, 0)
	local p: Plate = { gui = gui, fit = fit, name = name, detail = detail, row = row, amount = amount,
		scale = scale, rate = nil, paused = false, token = 0, width = WIDTH }
	plates[model] = p
	gui.Parent = model
	return p
end

local function amountText(p: Plate, text: string, color: Color3)
	p.amount.Text = text
	p.amount.TextColor3 = color
	p.row.Size = UDim2.fromOffset(measure(text, 16) + 22, 20)
end

local function tint(text: string, color: Color3): string
	return `<font color="#{color:ToHex()}">{text}</font>`
end

function CoinFx.update(model: Model, height: number, title: string, rarity: any, variant: string,
	level: number, fossil: boolean, rate: string?, paused: boolean)
	local p = plates[model] or makePlate(model)
	local color = if rarity and rarity.color then rarity.color:Lerp(white, .18) else white
	local variantStyle = Style.variants[variant]
	local tags = {}
	if rarity then
		table.insert(tags, tint(rarity.displayName, color))
	end
	if variantStyle then
		table.insert(tags, tint(variantStyle.name, variantStyle.color:Lerp(white, .32)))
	end
	if fossil then table.insert(tags, "Fossil") end
	table.insert(tags, `Lv. {level}`)
	local info = table.concat(tags, " · ")
	p.name.Text = title
	p.detail.Text = info
	local flat = info:gsub("<.->", "")
	local infoWidth = measure(flat, 14)
	p.detail.TextSize = math.min(14, math.floor(14 * (WIDTH-6) / math.max(1, infoWidth)))
	p.width = math.min(WIDTH, math.max(measure(title, 19), infoWidth, if rate then 100 else 0) + 10)
	p.gui.StudsOffsetWorldSpace = Vector3.new(0, height + math.clamp(height * .13, .4, .9), 0)
	p.token += 1
	p.rate = rate
	p.paused = paused
	p.scale.Scale = 1
	p.row.Visible = rate ~= nil
	if rate then
		amountText(p, rate, if paused then Style.colors.textDim else gold)
	end
	p.row.Position = UDim2.new(.5, 0, 0, 53)
	p.gui.Size = UDim2.fromOffset(WIDTH, if rate then 65 else 43)
end

function CoinFx.credit(model: Model, text: string)
	local p = plates[model]
	if not p or not p.rate or p.paused then return end
	p.token += 1
	local token = p.token
	amountText(p, text, Style.colors.luck)
	p.scale.Scale = .9
	TweenService:Create(p.scale, TweenInfo.new(.16, Enum.EasingStyle.Back), {Scale = 1.13}):Play()
	task.delay((settings.floatSeconds or 1.4) * .62, function()
		if plates[model] ~= p or p.token ~= token or not p.rate then return end
		amountText(p, p.rate, gold)
		TweenService:Create(p.scale, TweenInfo.new(.16), {Scale = 1}):Play()
	end)
end

-- Bildschirmabstände nur für aktive Begleiter prüfen. Eigene Pets zuerst.
local occupied: { Rect } = {}
local nextLayout = 0
function CoinFx.layout(owners: { any }, now: number)
	local camera = Workspace.CurrentCamera
	if not camera or now < nextLayout then return end
	nextLayout = now + .065
	local mobile = camera.ViewportSize.Y < 530
	table.clear(occupied)
	for _, owner in owners do
		for i = 1, owner.showCount do
			local e = owner.entities[i]
			local p: Plate? = if e and e.model then plates[e.model] else nil
			if not p then continue end
			local anchor = e.pos + p.gui.StudsOffsetWorldSpace
			local point, visible = camera:WorldToViewportPoint(anchor)
			if not visible or point.Z > p.gui.MaxDistance then
				p.gui.Enabled = false
				continue
			end
			local near = point.Z < (if mobile then 18 else 30)
			local zoom = if mobile then .58 elseif near then .7 else .62
			local height = math.ceil(((if near then 43 else 23) + (if p.rate then 22 else 0)) * zoom)
			local half = p.width * zoom / 2 + 2
			local bottom = point.Y
			for _ = 1, 3 do
				local before = bottom
				for _, r in occupied do
					if point.X + half > r.Min.X and point.X - half < r.Max.X
						and bottom > r.Min.Y and bottom - height < r.Max.Y then
						bottom = r.Min.Y - 3
					end
				end
				if bottom == before then break end
			end
			local shift = math.ceil(point.Y - bottom)
			p.gui.Enabled = shift <= height + 8 and bottom >= height
			if p.gui.Enabled then
				table.insert(occupied, Rect.new(point.X-half, bottom-height, point.X+half, bottom))
				p.fit.Scale = zoom
				p.detail.Visible = near
				p.row.Position = UDim2.new(.5, 0, 0, if near then 53 else 33)
				p.gui.Size = UDim2.fromOffset(math.ceil(WIDTH*zoom), height)
				p.gui.SizeOffset = Vector2.new(0, .5 + shift / height)
			end
		end
	end
end

--- Schwebende Zahl an einer Welt-Position (steigt auf, verblasst, verschwindet).
function CoinFx.float(position: Vector3, text: string, big: boolean?)
	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain == nil then
		return
	end
	local seconds = math.max(settings.floatSeconds or 1.4, 0.2)
	local rise = settings.floatRise or 3.5

	local anchor = Instance.new("Attachment")
	anchor.Name = "PetCoinFloat"
	anchor.Position = position -- Terrain liegt im Ursprung: Position = Welt-Position
	anchor.Parent = terrain

	local gui = Instance.new("BillboardGui")
	gui.Name = "PetCoinFloat"
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Active = false
	gui.MaxDistance = (settings.rateLabelMaxDistance or 60) * 1.5
	local scale = if big then 1 else 0.7
	gui.Size = UDim2.fromOffset(152 * scale, 26 * scale)
	gui.Adornee = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = font
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = gold
	label.TextStrokeColor3 = ink
	label.TextStrokeTransparency = 0.1
	label.Parent = gui
	gui.Parent = anchor

	local info = TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(anchor, info, { Position = position + Vector3.new(0, rise, 0) }):Play()
	local fade = TweenInfo.new(seconds * 0.5, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, seconds * 0.5)
	TweenService:Create(label, fade, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	task.delay(seconds + 0.1, function()
		anchor:Destroy()
	end)
end

return CoinFx
