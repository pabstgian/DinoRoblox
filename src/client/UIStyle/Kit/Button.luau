--!strict
--[[
	UIStyle/Kit/Button.luau – Bonbon-Buttons, X-Knopf, runde HUD-Knöpfe, roter Punkt mit Zahl, Icons.

	Bonbon-Aufbau (von hinten nach vorn):
	  Lip     ganze Fläche in dunkler Lippenfarbe, Kontur 3 px #14141F (umrandet den ganzen Knopf)
	  Body    Verlauf oben -> unten (Theme.buttons), endet Theme.candy.lipHeight über der Unterkante
	    Gloss    heller Glanzstreifen oben (weiss, 45 %)
	    Content  Icon links + Text (LuckiestGuy, weiss mit Kontur)
	    Sweep    Lichtstreifen beim Drüberfahren / Antippen
	Hover +7 % (Pop), Drücken 94 %, Feder beim Loslassen (Fx.interactive). Klick-Sound über Base.sound("click");
	Attribut AutoClickSound = false, damit der SoundController nicht doppelt spielt.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
	if type(asset) == "string" and asset ~= "" then
		p.Image = asset
		p.ScaleType = Enum.ScaleType.Fit
		return Base.new("ImageLabel", p, parent)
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

--- Roter Punkt oben rechts an `parent`. set(0) versteckt ihn, ab 100 "99+".
function Button.badge(parent: GuiObject, count: number?): Badge
	local size = Theme.sizes.badge
	local frame: Frame = Base.new("Frame", {
		Name = "Badge",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -size * 0.25, 0, size * 0.25),
		Size = UDim2.fromOffset(size, size),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = Theme.colors.badge,
		BackgroundTransparency = 0,
		ZIndex = 30,
		corner = Theme.corner.badge,
		stroke = { color = Theme.colors.outline, thickness = Theme.stroke.badge },
		pad = { l = 6, r = 6 },
		Visible = false,
	}, parent)
	local label: TextLabel = Base.text({
		Name = "Count",
		text = "",
		size = Theme.textSize.small,
		font = "number",
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = 31,
	}, frame)
	local current = 0
	local function set(n: number)
		n = math.max(0, math.floor(n))
		frame.Visible = n > 0
		label.Text = if n > 99 then "99+" else tostring(n)
		if n > current then
			Fx.pop(frame)
		end
		current = n
	end
	set(count or 0)
	return { frame = frame, set = set }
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

--- Bonbon-Button. opts:
---   text, icon (Name aus UiIcons oder Emoji), color ("confirm"|"deny"|"robux"|"info"|"inactive"|"amber"|Paar),
---   size (Vector2, virtuell; Standard Breite 200 × Theme.sizes.buttonHeight), position, anchor, parent,
---   textSize, onClick(), sound ("click" Standard; "buy", "sell", "claim" ...), pill = { icon, text } (kleiner
---   Preis unter dem Knopf, z. B. Mehr Platz), round = true (Kreis statt abgerundet), name, layoutOrder, zIndex.
function Button.candy(opts: { [string]: any }): Candy
	local size: Vector2 = opts.size or Vector2.new(200, Theme.sizes.buttonHeight)
	local colors = pairOf(opts.color)
	local enabledColors = colors
	local radius = if opts.round then Theme.corner.round else Theme.corner.button
	local lip = Theme.candy.lipHeight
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
		transparency = NumberSequence.new(0, 0.5),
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
	button.Activated:Connect(function()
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
	return Button.candy({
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
