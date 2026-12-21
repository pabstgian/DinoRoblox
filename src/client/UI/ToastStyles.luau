--!strict
-- UI/ToastStyles: gemeinsame Karten für Spielmeldungen, Ei-Hinweise und Auto Open.
-- Kit und DrawHud steuern jeweils Stapel, Einblenden und Aufräumen.

local TweenService = game:GetService("TweenService")
local TextService = game:GetService("TextService")

local UIStyle = script.Parent.Parent:WaitForChild("UIStyle")
local Style = require(UIStyle:WaitForChild("Theme") :: ModuleScript)
local Kit = UIStyle:WaitForChild("Kit")
local Base = require(Kit:WaitForChild("Base") :: ModuleScript)
local Button = require(Kit:WaitForChild("Button") :: ModuleScript)
local C = Style.colors

local ToastStyles = {}

ToastStyles.Settings = {
	--- Breite (virtuelle Pixel, Kit skaliert mit UIScale) normal / festlich.
	width = 380,
	widthFestive = 430,
	--- Festliche Meldungen bleiben mindestens so lange (Sekunden).
	festiveMinSeconds = 3, -- 19.12.2026: vorher 4.5
	textSize = 18,
	titleSize = 22,
	bodySizeFestive = 17,
	titleFont = Style.fonts.title,
	textFont = Style.fonts.text,
}
local S = ToastStyles.Settings

type Family = { top: Color3, bottom: Color3 }
local FAMILY: { [string]: Family } = {
	blue = Style.families.blue,
	green = Style.families.green,
	amber = Style.families.amber,
	red = Style.buttons.deny,
	purple = Style.families.social,
}

-- Einteilung
---------------------------------------------------------------------------
export type Info = {
	family: Family,
	icon: string,
	festive: boolean,
	title: string?,
	bad: boolean,
	warn: boolean,
}

-- Freischaltungen am Text erkennen (nur bei "success"). Reihenfolge = Vorrang.
local FESTIVE_RULES: { { find: { string }, title: string, icon: string, family: string } } = {
	{ find = { "neues zeitalter", "zeitalter offen", "zeitalter freigeschaltet", "etappe", "new era", "era open", "era unlocked", "next era" }, title = "NEW ERA!", icon = "star", family = "green" },
	{ find = { "neu offen", "ei freigeschaltet", "neues ei", "eier freigeschaltet", "new egg", "egg unlocked", "eggs unlocked", "newly open" }, title = "NEW EGG!", icon = "eggHatch", family = "amber" },
	{ find = { "rebirth" }, title = "REBIRTH!", icon = "rebirth", family = "purple" },
	{ find = { "trait", "merkmal" }, title = "NEW TRAIT!", icon = "dna", family = "purple" },
	{ find = { "premium" }, title = "PREMIUM!", icon = "premiumPass", family = "amber" },
	{ find = { "saison-pass", "saison%-pass", "season pass", "season%-pass" }, title = "SEASON PASS", icon = "season", family = "purple" },
	{ find = { "neu im lexikon", "new in the index", "in the index" }, title = "NEW IN THE INDEX!", icon = "lexicon", family = "blue" },
	{ find = { "freigeschaltet", "geschafft", "unlocked" }, title = "UNLOCKED!", icon = "star", family = "amber" },
}

function ToastStyles.classify(text: string, kind: string?): Info
	local k = kind or "info"
	if k == "error" or k == "danger" then
		return { family = FAMILY.red, icon = "close", festive = false, bad = true, warn = false }
	elseif k == "warning" then
		return { family = FAMILY.amber, icon = "warning", festive = false, bad = false, warn = true }
	elseif k == "champion" then
		return { family = FAMILY.amber, icon = "trophy", festive = true, title = "GREAT!", bad = false, warn = false }
	end
	local explicit = k == "unlock" or k == "celebrate" or k == "reward"
	if k == "success" or explicit then
		local lower = string.lower(text)
		for _, rule in FESTIVE_RULES do
			for _, needle in rule.find do
				if string.find(lower, needle, 1, true) then
					return { family = FAMILY[rule.family], icon = rule.icon, festive = true, title = rule.title, bad = false, warn = false }
				end
			end
		end
		if explicit then
			return { family = FAMILY.amber, icon = if k == "reward" then "gift" else "star", festive = true, title = "UNLOCKED!", bad = false, warn = false }
		end
		return { family = FAMILY.green, icon = "check", festive = false, bad = false, warn = false }
	end
	return { family = FAMILY.blue, icon = "info", festive = false, bad = false, warn = false }
end

--- Emoji und Zeichen am Anfang weg (das Icon steht schon links).
local function cleanText(text: string): string
	local ok, result = pcall(function(): string
		for position, code in utf8.codes(text) do
			if code < 0x2000 and code ~= 32 then
				return string.sub(text, position)
			end
		end
		return text
	end)
	return if ok then result else text
end

local function plain(text: string): string
	return (string.gsub(string.lower(text), "[%p%s]", ""))
end

---------------------------------------------------------------------------
-- Die Karte hat feste, vorab gemessene Abmessungen. So bleiben die Zeilen
-- während des Pop-ins und bei wechselndem Text im Auto-Modus an ihrem Platz.
---------------------------------------------------------------------------

export type Notice = {
	width: number,
	family: Family,
	icon: string,
	text: string,
	title: string?,
	richTitle: boolean?,
	color: Color3?,
	seconds: number?,
	festive: boolean?,
	alternate: boolean?,
	actionHeight: number?,
	actionWidth: number?,
}

local function studs(parent: Frame, radius: number, transparency: number)
	local pattern = Style.studs
	if pattern.enabled then
		Base.new("ImageLabel", {
			Name = "Studs",
			Size = UDim2.fromScale(1, 1),
			Image = pattern.image,
			ScaleType = Enum.ScaleType.Tile,
			TileSize = UDim2.fromOffset(pattern.tile, pattern.tile),
			ImageTransparency = transparency,
			corner = radius,
		}, parent)
	end
end

local function emblem(parent: Frame, opts: Notice, side: number, y: number)
	local radius = if opts.alternate then Style.corner.round else Style.corner.card
	local tile = Base.new("Frame", {
		Name = "Emblem",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(10, y),
		Size = UDim2.fromOffset(side, side),
		BackgroundColor3 = C.white,
		corner = radius,
		stroke = C.outline,
		gradient = opts.family,
		ZIndex = 2,
	}, parent)
	studs(tile, radius, Style.studs.buttonTransparency)
	Base.new("Frame", {
		Name = "Highlight",
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		corner = radius - 2,
		stroke = { color = C.white, thickness = 1.5, transparency = 0.5 },
	}, tile)
	Button.icon(opts.icon, side - 6, tile, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Rotation = if opts.festive then -9 else 0,
		ZIndex = 3,
	})
	if opts.festive and opts.icon ~= "star" then
		Button.icon("star", 20, tile, {
			Name = "Sparkle",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(1, -3, 0, 4),
			Rotation = 15,
			ZIndex = 4,
		})
	end
end

local function timer(parent: Frame, family: Family, x: number, y: number, width: number, seconds: number)
	local track = Base.new("Frame", {
		Name = "Timer",
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, 4),
		BackgroundColor3 = C.outline,
		corner = 2,
		ZIndex = 2,
	}, parent)
	local fill = Base.new("Frame", {
		Name = "Remaining",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.white,
		gradient = { color = ColorSequence.new(family.bottom, family.top), rotation = 0 },
		corner = 2,
		ZIndex = 3,
	}, track)
	TweenService:Create(fill, TweenInfo.new(seconds, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(0, 1) }):Play()
end

local function line(parent: Frame, name: string, text: string, pos: Vector2, size: Vector2,
	fontSize: number, color: Color3, rich: boolean): TextLabel
	local title = name == "Title"
	local label: TextLabel = Base.new("TextLabel", {
		Name = name,
		Position = UDim2.fromOffset(pos.X, pos.Y),
		Size = UDim2.fromOffset(size.X, size.Y),
		Font = if title then S.titleFont else S.textFont,
		TextSize = fontSize,
		Text = text,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextScaled = true,
		TextWrapped = not title,
		RichText = rich,
		ZIndex = 3,
	}, parent)
	Base.new("UITextSizeConstraint", { MinTextSize = 9, MaxTextSize = fontSize }, label)
	return label
end

function ToastStyles.notice(parent: Instance, opts: Notice): (CanvasGroup, TextLabel?, TextLabel)
	local family = opts.family
	local side = if opts.festive then 56 elseif opts.title then 48 else 42
	local x = side + 24
	local width = opts.width - 8 - x - 16 - (opts.actionWidth or 0)
	local titleHeight = if opts.title then 26 else 0
	local bodySize = if opts.title then S.bodySizeFestive else S.textSize
	local bodyHeight = if opts.actionWidth then 36 else 24
	if not opts.actionWidth then
		local bounds = TextService:GetTextSize(opts.text, bodySize, S.textFont, Vector2.new(width - 8, 1000))
		bodyHeight = math.clamp(math.ceil(bounds.Y) + 5, bodyHeight, bodySize * 4 + 6)
	end
	local textHeight = bodyHeight + titleHeight
	local timerHeight = if opts.seconds then 8 else 0
	local contentHeight = math.max(side + 18, textHeight + 16 + timerHeight)
	local height = contentHeight + (opts.actionHeight or 0)
	local group: CanvasGroup = Base.new("CanvasGroup", {
		Name = "Toast",
		Size = UDim2.fromOffset(opts.width, height + 8),
		GroupTransparency = 1,
	}, parent)
	-- Innenliegende Farbkontur, vier Pixel Luft für die Aussenkontur im CanvasGroup.
	local rim = Base.new("Frame", {
		Name = "Rim",
		Position = UDim2.fromOffset(4, 4),
		Size = UDim2.new(1, -8, 1, -8),
		BackgroundColor3 = C.white,
		corner = Style.corner.header,
		stroke = { color = C.outline, thickness = 3 },
		gradient = {
			top = C.fieldStroke:Lerp(family.top, if opts.festive or opts.alternate then 0.95 else 0.48),
			bottom = C.field:Lerp(family.bottom, if opts.festive or opts.alternate then 0.9 else 0.38),
		},
	}, group)
	local panel = Base.new("Frame", {
		Name = "Panel",
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -4),
		BackgroundColor3 = C.white,
		corner = Style.corner.card,
		gradient = {
			top = C.panelTop:Lerp(family.bottom, if opts.alternate then 0.42 else 0.16),
			bottom = C.panelBottom,
		},
	}, rim)
	studs(panel, Style.corner.card, Style.studs.transparency)
	emblem(rim, opts, side, contentHeight / 2)
	local y = math.floor((contentHeight - textHeight - timerHeight) / 2)
	local title: TextLabel? = nil
	if opts.title then
		title = line(rim, "Title", opts.title, Vector2.new(x, y), Vector2.new(width, titleHeight),
			S.titleSize, if opts.richTitle then C.text else family.top, opts.richTitle == true)
	end
	local body = line(rim, "Text", opts.text, Vector2.new(x, y + titleHeight), Vector2.new(width, bodyHeight),
		bodySize, opts.color or C.text, false)
	if opts.seconds then
		timer(rim, family, x, contentHeight - 12, width, opts.seconds)
	end
	return group, title, body
end

--- Baut eine unsichtbare Meldung für Kit.toast. Bei unbekanntem Design greift dessen Ersatz.
function ToastStyles.build(style: string, container: Instance, text: string, kind: string?, seconds: number): (CanvasGroup?, number)
	if style ~= "A" and style ~= "B" then
		return nil, seconds
	end
	local info = ToastStyles.classify(text, kind)
	local duration = if info.festive then math.max(seconds, S.festiveMinSeconds) else seconds
	local body = cleanText(text)
	local group = ToastStyles.notice(container, {
		width = if info.festive then S.widthFestive else S.width,
		family = info.family,
		icon = info.icon,
		title = info.title,
		text = if info.title and plain(body) == plain(info.title) then "Keep it up!" else body,
		seconds = duration,
		festive = info.festive,
		alternate = style == "B",
	})
	return group, duration
end

function ToastStyles.isFestive(text: string, kind: string?): boolean
	return ToastStyles.classify(text, kind).festive
end

return ToastStyles
