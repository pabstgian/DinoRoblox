--!strict
--[[
	UIStyle/Kit/Button.luau – Bonbon-Buttons, X-Knopf, runde HUD-Knöpfe, roter Punkt mit Zahl, Icons.

	Bonbon-Aufbau (von hinten nach vorn):
	  Lip     ganze Fläche in dunkler Lippenfarbe, Kontur 3 px #14141F (umrandet den ganzen Knopf)
	  Body    Verlauf oben -> unten (Theme.buttons), endet Theme.candy.lipHeight über der Unterkante
	    Gloss    heller Glanzstreifen oben (weiss, 45 %)
	    Content  Icon links + Text (Fredoka, weiss mit Kontur)
	    Sweep    Lichtstreifen beim Drüberfahren / Antippen
	Hover +4,5 % (Pop), Drücken 94 %, Feder beim Loslassen (Fx.interactive). Klick-Sound über Base.sound("click");
	Attribut AutoClickSound = false, damit der SoundController nicht doppelt spielt.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Base = require(script.Parent.Base)
local Fx = require(script.Parent.Fx)
local Theme = require(script.Parent.Parent.Theme)

local Button = {}

---------------------------------------------------------------------------
-- Icons (Config/UiIcons: Asset-ID, sonst Emoji; unbekannter Name = Text selbst)
---------------------------------------------------------------------------
local uiIcons: any = nil
local function icons(): any
	if uiIcons == nil then
		local shared = ReplicatedStorage:FindFirstChild("Shared")
		local config = shared and shared:FindFirstChild("Config")
		local module = config and config:FindFirstChild("UiIcons")
		if module and module:IsA("ModuleScript") then
			local ok, result = pcall(require, module)
			uiIcons = if ok then result else false
		else
			return nil
		end
	end
	return if uiIcons == false then nil else uiIcons
end

-- Das Menü teilt sich eine 1024 × 1024 grosse Textur. Die Ausschnitte berücksichtigen die
-- unterschiedlichen Ränder der Zeichnungen. Z ist die Kantenlänge in Pixeln.
local MENU_SHEET = "rbxassetid://82755065527527"
local MENU_ICONS: { [string]: Vector3 } = {
	shop = Vector3.new(7, 12, 333),
	inventory = Vector3.new(335, 13, 336),
	team = Vector3.new(678, 3, 341),
	lexicon = Vector3.new(5, 349, 334),
	trade = Vector3.new(338, 349, 331),
	rebirth = Vector3.new(676, 352, 327),
	gift = Vector3.new(4, 681, 339),
	settings = Vector3.new(342, 684, 330),
	season = Vector3.new(671, 671, 353),
}

-- IsLoaded bleibt bei unsichtbaren Fenstern false. Die gemeinsame Textur
-- einmal vorladen und erst bei Erfolg die bisherigen Einzelbilder ersetzen.
local sheetReady = false
local pending: { [ImageLabel]: Vector3 }? = {}

local function showSprite(image: ImageLabel, rect: Vector3)
	image.ImageRectOffset = Vector2.new(rect.X, rect.Y)
	image.ImageRectSize = Vector2.new(rect.Z, rect.Z)
	image.Image = MENU_SHEET
end

task.defer(function()
	local probe = Instance.new("ImageLabel")
	probe.Image = MENU_SHEET
	local ok = pcall(function()
		game:GetService("ContentProvider"):PreloadAsync({ probe }, function(_, status)
			sheetReady = status == Enum.AssetFetchStatus.Success
		end)
	end)
	probe:Destroy()
	local queue = pending
	pending = nil
	if ok and sheetReady and queue then
		for image, rect in queue do
			if image.Parent then
				showSprite(image, rect)
			end
		end
	end
end)

--- 22.12.2026 (Wunsch des Nutzers): Triple Open sieht überall aus wie auf dem Gamepass (blaues Ei vor zwei goldenen, ×3).
local TRIPLE_EGGS = { { "eggGolden", 0.27, 0.45, 0.62, -9 }, { "eggGolden", 0.73, 0.45, 0.62, 9 }, { "eggRare", 0.5, 0.45, 0.8, 0 } }
local function tripleOpen(size: number, p: { [string]: any }, parent: Instance?): GuiObject
	local frame: Frame = Base.new("Frame", p, parent)
	for i, egg in TRIPLE_EGGS do
		Button.icon(egg[1], size, frame, {
			Name = "Egg" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(egg[2], egg[3]),
			Size = UDim2.fromScale(egg[4], egg[4]),
			Rotation = egg[5],
			ZIndex = frame.ZIndex + (if i == 3 then 1 else 0),
		})
	end
	Base.text({
		Name = "Count",
		text = "×3",
		font = "title",
		size = math.max(8, math.floor(size * 0.4)),
		color = Color3.fromRGB(255, 236, 92),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1.04),
		Size = UDim2.fromScale(0.8, 0.44),
		TextScaled = true,
		textStroke = math.clamp(size * 0.05, 1.5, 4),
		ZIndex = frame.ZIndex + 2,
	}, frame)
	return frame
end

--- Icon als GuiObject (ImageLabel bei Asset-ID, sonst TextLabel mit Emoji/Text). `size` = Kantenlänge.
function Button.icon(name: string, size: number, parent: Instance?, props: { [string]: any }?): GuiObject
	local lib = icons()
	local asset = lib and lib.assetIds and lib.assetIds[name]
	local p: { [string]: any } = {
		Name = "Icon",
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
	}
	for k, v in props or {} do
		p[k] = v
	end
	if name == "tripleOpen" then
		return tripleOpen(size, p, parent)
	end
	if type(asset) == "string" and asset ~= "" then
		p.Image = asset
		p.ScaleType = Enum.ScaleType.Fit
		local image: ImageLabel = Base.new("ImageLabel", p, parent)
		local rect = MENU_ICONS[name]
		if rect then
			local queue = pending
			if sheetReady then
				showSprite(image, rect)
			elseif queue then
				queue[image] = rect
			end
		end
		return image
	end
	local glyph = (lib and lib.emoji and lib.emoji[name]) or name
	p.Text = glyph
	p.TextSize = math.floor(size * 0.86)
	p.Font = Theme.fonts.title
	p.TextXAlignment = Enum.TextXAlignment.Center
	-- STUDIO-TEST: Kontur um Emoji (UIStroke Contextual) – bei Bildern später durch Asset ersetzt
	p.textStroke = if #glyph <= 3 and glyph:match("^[%w%p ]+$") then nil else false
	return Base.new("TextLabel", p, parent)
end

---------------------------------------------------------------------------
-- Roter Punkt mit Zahl
---------------------------------------------------------------------------
export type Badge = { frame: Frame, set: (count: number) -> () }
export type TextBadge = { frame: Frame, set: (text: string?) -> () }

--- Der Text belegt immer die ganze Fläche. Bei mehreren Ziffern wächst nur der Hintergrund.
function Button.textBadge(parent: GuiObject, tileSize: number?): TextBadge
	local size = if tileSize then math.min(Theme.sizes.badge, math.round(tileSize * 0.4)) else Theme.sizes.badge
	local fontSize = math.round(size * 0.72)
	local frame: Frame = Base.new("Frame", {
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -size * 0.25, 0, size * 0.25),
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		gradient = Theme.buttons.deny,
		ZIndex = 30,
		corner = Theme.corner.badge,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.badge },
		Visible = false,
	}, parent)
	local rim = Base.new("UIStroke", {
		Name = "Highlight",
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		Thickness = size * 0.07,
		Color = Theme.colors.white,
		ZIndex = 2,
	}, frame)
	Base.gradient(rim, { transparency = NumberSequence.new(0.26, 1) })
	local label: TextLabel = Base.text({
		Name = "Count",
		size = fontSize,
		font = "number",
		color = Theme.colors.white,
		align = "Center",
		TextYAlignment = Enum.TextYAlignment.Center,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		textStroke = Theme.textStrokeFor(fontSize),
		ZIndex = 31,
	}, frame)
	local function set(text: string?)
		local value = text or ""
		if label.Text == value then return end
		label.Text = value
		frame.Visible = value ~= ""
		if not frame.Visible then return end

		local width = size
		if #value > 1 then
			local bounds = TextService:GetTextSize(value, fontSize, label.Font, Vector2.new(1000, size))
			width = math.max(size, math.ceil(bounds.X + size * 0.44))
		end
		-- Zur Kachelmitte verbreitern, auch beim Abzeichen links an Rebirth.
		local edge = size * 0.5 / width
		frame.AnchorPoint = Vector2.new(if frame.Position.X.Scale == 0 then edge else 1 - edge, 0.5)
		frame.Size = UDim2.fromOffset(width, size)
		Fx.pop(frame)
	end
	return { frame = frame, set = set }
end

--- Zahlenabzeichen: set(0) versteckt es, ab 100 steht dort "99+".
function Button.badge(parent: GuiObject, count: number?): Badge
	local badge = Button.textBadge(parent)
	local function set(n: number)
		n = math.max(0, math.floor(n))
		badge.set(if n == 0 then nil elseif n > 99 then "99+" else tostring(n))
	end
	set(count or 0)
	return { frame = badge.frame, set = set }
end

---------------------------------------------------------------------------
-- Bonbon-Button
---------------------------------------------------------------------------
export type Candy = {
	button: TextButton,
	body: Frame,
	label: TextLabel,
	setText: (text: string) -> (),
	setColor: (color: string | Theme.Pair) -> (),
	setEnabled: (enabled: boolean) -> (),
	setBadge: (count: number) -> (),
	sweep: (number?) -> (),
	destroy: () -> (),
}

local function pairOf(color: any): Theme.Pair
	if type(color) == "table" and color.top then
		return color
	end
	return (Theme.buttons :: any)[color or "confirm"] or Theme.buttons.confirm
end

--- 19.12.2026: Knopf, den man `seconds` lang halten muss. Loslassen oder Wegziehen bricht ab. Maus, Finger, Enter und A.
local function bindHold(button: TextButton, body: Frame, radius: any, z: number, seconds: number, isEnabled: () -> boolean, done: () -> ())
	local fill: Frame = Base.new("Frame", {
		Name = "HoldFill",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = z + 2,
		Visible = false,
		corner = radius,
	}, body)
	local gradient = Instance.new("UIGradient")
	gradient.Parent = fill
	local connection: RBXScriptConnection? = nil
	local function cancel()
		if connection then
			connection:Disconnect()
			connection = nil
		end
		fill.Visible = false
	end
	local function begin(input: InputObject)
		cancel()
		if not isEnabled() then
			Base.sound("error")
			return
		end
		local startedAt = os.clock()
		connection = RunService.Heartbeat:Connect(function()
			if input.UserInputState == Enum.UserInputState.End or input.UserInputState == Enum.UserInputState.Cancel or not button:IsDescendantOf(game) then
				cancel()
				return
			end
			local progress = math.clamp((os.clock() - startedAt) / seconds, 0, 1)
			if progress >= 1 then
				cancel()
				done()
				return
			end
			local edge = math.clamp(progress, 0.002, 0.996)
			gradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.45),
				NumberSequenceKeypoint.new(edge, 0.45),
				NumberSequenceKeypoint.new(edge + 0.002, 1),
				NumberSequenceKeypoint.new(1, 1),
			})
			fill.Visible = true
		end)
	end
	button.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			begin(input)
		end
	end)
	button.InputEnded:Connect(function(input: InputObject)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			cancel()
		end
	end)
	button.MouseLeave:Connect(cancel)
	-- Gamepad und Tastatur: der ausgewählte Knopf
	local keys = UserInputService.InputBegan:Connect(function(input: InputObject)
		if GuiService.SelectedObject == button and (input.KeyCode == Enum.KeyCode.ButtonA or input.KeyCode == Enum.KeyCode.Return) then
			begin(input)
		end
	end)
	button.Destroying:Connect(function()
		cancel()
		keys:Disconnect()
	end)
end

--- Bonbon-Button. opts:
---   text, icon (Name aus UiIcons oder Emoji), color ("confirm"|"deny"|"robux"|"info"|"inactive"|"amber"|Paar),
---   size (Vector2, virtuell; Standard Breite 200 × Theme.sizes.buttonHeight), position, anchor, parent,
---   textSize, onClick(), sound ("click" Standard; "buy", "sell", "claim" ...), pill = { icon, text } (kleiner
---   Preis unter dem Knopf, z. B. Mehr Platz), hold = Sekunden (nur wirksam, wenn man so lange gedrückt hält;
---   ein Balken füllt den Knopf), round = true (Kreis statt abgerundet), name, layoutOrder, zIndex.
function Button.candy(opts: { [string]: any }): Candy
	local size: Vector2 = opts.size or Vector2.new(200, Theme.sizes.buttonHeight)
	local colors = pairOf(opts.color)
	local enabledColors = colors
	local radius = if opts.round then Theme.corner.round else Theme.corner.button
	local lip = math.min(Theme.candy.lipHeight, math.floor(size.Y * 0.1))
	local z = opts.zIndex or 1

	local button: TextButton = Base.new("TextButton", {
		Name = opts.name or "Candy",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromOffset(size.X, size.Y),
		Position = opts.position,
		AnchorPoint = opts.anchor,
		LayoutOrder = opts.layoutOrder or 0,
		ZIndex = z,
		textStroke = false,
	}, opts.parent)
	button:SetAttribute("AutoClickSound", false)

	-- 10.12.2026: Schatten unter dem Knopf, damit er aus der Fläche heraussticht
	local shadowOffset = Theme.candy.shadowOffset or 0
	if shadowOffset > 0 and opts.shadow ~= false then
		Base.new("Frame", {
			Name = "Shadow",
			Position = UDim2.fromOffset(0, shadowOffset),
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Theme.colors.outline,
			BackgroundTransparency = Theme.candy.shadowTransparency or 0.6,
			ZIndex = z - 1,
			corner = radius,
		}, button)
	end

	local lipFrame: Frame = Base.new("Frame", {
		Name = "Lip",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Theme.lipColor(colors),
		BackgroundTransparency = 0,
		ZIndex = z,
		corner = radius,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.button },
	}, button)
	local body: Frame = Base.new("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 1, -lip),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = 0,
		ZIndex = z + 1,
		corner = radius,
	}, button)
	local bodyGradient = Base.gradient(body, colors)
	-- Die Kante bleibt beim Farbwechsel (Sperre, Auswahl) auf der Innenseite.
	Base.new("UIStroke", {
		Name = "Rim",
		Color = Theme.colors.white,
		Transparency = 0.58,
		Thickness = 1.5,
		BorderStrokePosition = Enum.BorderStrokePosition.Inner,
	}, body)
	-- Noppen wie in der Referenz (Kachel aus Theme.studs, ohne Bild: keine)
	if Theme.studs.enabled and Theme.studs.image ~= "" and opts.studs ~= false then
		Base.new("ImageLabel", {
			Name = "Studs",
			Size = UDim2.fromScale(1, 1),
			Image = Theme.studs.image,
			ImageTransparency = Theme.studs.buttonTransparency,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(Theme.studs.tile, Theme.studs.tile),
			ZIndex = z + 1,
			corner = radius,
		}, body)
	end
	local inset = Theme.candy.glossInset
	local gloss: Frame = Base.new("Frame", {
		Name = "Gloss",
		Position = UDim2.fromOffset(inset, math.max(2, inset - 2)),
		Size = UDim2.new(1, -2 * inset, Theme.candy.glossHeight, 0),
		BackgroundColor3 = Theme.colors.white,
		BackgroundTransparency = Theme.candy.glossTransparency,
		ZIndex = z + 2,
		corner = if opts.round then Theme.corner.round else math.max(4, radius - 4),
	}, body)
	Base.gradient(gloss, {
		rotation = 90,
		transparency = NumberSequence.new(0.1, 0.86),
	})

	local content: Frame = Base.new("Frame", {
		Name = "Content",
		Size = UDim2.fromScale(1, 1),
		ZIndex = z + 3,
		list = { dir = "H", gap = Theme.candy.iconGap, ha = "Center", va = "Center" },
		pad = { l = 8, r = 8 },
	}, body)
	local textSize = opts.textSize or math.floor(math.min(Theme.textSize.button, (size.Y - lip) * 0.5))
	if opts.icon then
		local iconSize = math.floor((size.Y - lip) * (opts.iconScale or 0.66))
		Button.icon(opts.icon, iconSize, content, { LayoutOrder = 1, ZIndex = z + 3, Rotation = opts.iconRotation or 0 })
	end
	local label: TextLabel = Base.text({
		Name = "Label",
		text = opts.text or "",
		size = textSize,
		font = "title",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 2,
		ZIndex = z + 3,
	}, content)
	label.Visible = (opts.text or "") ~= ""

	local play = Fx.sweep(body, radius, z + 4)

	if opts.pill then
		local pill: Frame = Base.new("Frame", {
			Name = "Pill",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, 2),
			Size = UDim2.fromOffset(0, 22),
			AutomaticSize = Enum.AutomaticSize.X,
			BackgroundColor3 = Theme.colors.field,
			BackgroundTransparency = 0,
			ZIndex = z + 5,
			corner = Theme.corner.round,
			stroke = { color = Theme.colors.outline, thickness = 2 },
			list = { dir = "H", gap = 3, ha = "Center", va = "Center" },
			pad = { l = 8, r = 8 },
		}, button)
		if opts.pill.icon then
			Button.icon(opts.pill.icon, 16, pill, { LayoutOrder = 1, ZIndex = z + 6 })
		end
		Base.text({
			Name = "Price",
			text = opts.pill.text or "",
			size = Theme.textSize.small,
			font = "number",
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = 2,
			ZIndex = z + 6,
		}, pill)
	end

	local badge: Badge? = nil
	local enabled = true

	Fx.interactive(button, button, play)
	if type(opts.hold) == "number" and opts.hold > 0 then
		bindHold(button, body, radius, z, opts.hold, function()
			return enabled
		end, function()
			Base.sound(opts.sound or "click")
			if opts.onClick then
				opts.onClick()
			end
		end)
	end
	button.Activated:Connect(function()
		if type(opts.hold) == "number" and opts.hold > 0 then
			return -- 19.12.2026: kurzer Klick zählt nicht (bindHold)
		end
		if not enabled then
			Base.sound("error")
			return
		end
		Base.sound(opts.sound or "click")
		if opts.onClick then
			opts.onClick()
		end
	end)

	local function applyColors(c: Theme.Pair)
		bodyGradient.Color = ColorSequence.new(c.top, c.bottom)
		lipFrame.BackgroundColor3 = Theme.lipColor(c)
	end

	local handle: Candy = {
		button = button,
		body = body,
		label = label,
		sweep = play,
		setText = function(text: string)
			label.Text = text
			label.Visible = text ~= ""
		end,
		setColor = function(color: string | Theme.Pair)
			enabledColors = pairOf(color)
			if enabled then
				applyColors(enabledColors)
			end
		end,
		setEnabled = function(value: boolean)
			enabled = value
			button:SetAttribute("Disabled", not value)
			applyColors(if value then enabledColors else Theme.buttons.inactive)
		end,
		setBadge = function(count: number)
			local b = badge or Button.badge(button, 0)
			badge = b
			b.set(count)
		end,
		destroy = function()
			button:Destroy()
		end,
	}
	return handle
end

--- Roter X-Knopf (Schliessen). Ragt über die Ecke, wenn ihn Panel platziert.
function Button.close(opts: { [string]: any }): Candy
	local s = opts.size or Theme.sizes.closeButton
	local close = Button.candy({
		name = "Close",
		text = "X",
		color = "deny",
		size = Vector2.new(s, s),
		textSize = math.floor(s * 0.62),
		position = opts.position,
		anchor = opts.anchor,
		parent = opts.parent,
		zIndex = opts.zIndex,
		sound = "click",
		onClick = opts.onClick,
	})
	local outline = close.label:FindFirstChild("TextOutline")
	if outline and outline:IsA("UIStroke") then
		outline.Color = Theme.buttons.deny.bottom:Lerp(Theme.colors.outline, 0.6)
	end
	return close
end

--- HUD-Kachel (Referenz: eckig, Noppen, grosses schräges Icon), kleiner Text darunter, roter Punkt.
--- opts wie candy + label. round = true gibt den alten runden Knopf.
function Button.round(opts: { [string]: any }): Candy
	local s = opts.size or Theme.sizes.hudSideButton
	local handle = Button.candy({
		name = opts.name or "RoundButton",
		icon = opts.icon,
		iconScale = opts.iconScale or 0.9,
		iconRotation = opts.iconRotation or -8,
		color = opts.color or "info",
		size = Vector2.new(s, s),
		round = opts.round == true,
		position = opts.position,
		anchor = opts.anchor,
		parent = opts.parent,
		layoutOrder = opts.layoutOrder,
		zIndex = opts.zIndex,
		onClick = opts.onClick,
	})
	if opts.label then
		-- Lange Wörter (z. B. "Belohnung" auf dem Handy) werden kleiner statt in den Nachbarknopf zu laufen.
		local caption = Base.text({
			Name = "Caption",
			text = opts.label,
			size = Theme.textSize.small,
			font = "title",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, -2),
			Size = UDim2.new(1, 16, 0, 18),
			TextScaled = true,
			ZIndex = (opts.zIndex or 1) + 6,
		}, handle.button)
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = Theme.textSize.small
		limit.MinTextSize = 8
		limit.Parent = caption
	end
	return handle
end

return Button
