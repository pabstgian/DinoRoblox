--!strict
-- UI/ToastStyles: gemeinsame Karten für Spielmeldungen, Ei-Hinweise und Auto Open.
-- Kit und DrawHud steuern jeweils Stapel, Einblenden und Aufräumen.
-- 22.12.2026 (Wunsch des Nutzers, Entwurf A "Bunte Leiste"): runde Leiste in der Farbe der Meldung, nur so breit wie ihr
-- Text, das Icon ragt links heraus (kein Viereck, kein Info-Zeichen, kein Zeitbalken). Passt zur Anzeige "REWARD READY!".

local TextService = game:GetService("TextService")

local UIStyle = script.Parent.Parent:WaitForChild("UIStyle")
local Style = require(UIStyle:WaitForChild("Theme") :: ModuleScript)
local Kit = UIStyle:WaitForChild("Kit")
local Base = require(Kit:WaitForChild("Base") :: ModuleScript)
local Button = require(Kit:WaitForChild("Button") :: ModuleScript)
local C = Style.colors

local ToastStyles = {}

ToastStyles.Settings = {
	--- Grösste Breite (virtuelle Pixel, Kit skaliert mit UIScale) normal / festlich.
	width = 420,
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
	return { family = FAMILY.blue, icon = "dino", festive = false, bad = false, warn = false } -- Dino-Spur statt "i"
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
-- Die Leiste hat feste, vorab gemessene Abmessungen. So bleiben die Zeilen
-- während des Pop-ins und bei wechselndem Text im Auto-Modus an ihrem Platz.
---------------------------------------------------------------------------

export type Notice = {
	width: number, -- grösste Breite; mit actionWidth immer genau so breit
	family: Family,
	icon: string,
	text: string,
	title: string?,
	richTitle: boolean?,
	actionHeight: number?,
	actionWidth: number?,
	minWidth: number?, -- kleinste Breite der Leiste (Platz für Knöpfe)
}

local PAD = 7 -- Luft im CanvasGroup für Kontur, Schatten und Icon

local function measure(text: string, size: number, font: Enum.Font, width: number): Vector2
	return TextService:GetTextSize(text, size, font, Vector2.new(width, 1000))
end

local function line(parent: Frame, name: string, text: string, pos: Vector2, size: Vector2,
	fontSize: number, rich: boolean, fit: boolean): TextLabel
	local title = name == "Title"
	local label: TextLabel = Base.new("TextLabel", {
		Name = name,
		Position = UDim2.fromOffset(pos.X, pos.Y),
		Size = UDim2.fromOffset(size.X, size.Y),
		Font = if title then S.titleFont else S.textFont,
		TextSize = fontSize,
		Text = text,
		TextColor3 = C.white,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextScaled = fit,
		TextWrapped = not title,
		RichText = rich,
		ZIndex = 5,
	}, parent)
	if fit then
		Base.new("UITextSizeConstraint", { MinTextSize = 9, MaxTextSize = fontSize }, label)
	end
	return label
end

function ToastStyles.notice(parent: Instance, opts: Notice): (CanvasGroup, TextLabel?, TextLabel)
	local family = opts.family
	local iconSize = if opts.title then 64 else 52
	local barX = PAD + math.floor(iconSize * 0.38)
	local textX = math.floor(iconSize * 0.72)
	local fixed = opts.actionWidth ~= nil
	local maxWidth = opts.width - barX - PAD - textX - 20 - (opts.actionWidth or 0)

	local bodySize = if opts.title then S.bodySizeFestive else S.textSize
	local bounds = measure(opts.text, bodySize, S.textFont, maxWidth - 8)
	local bodyHeight = if fixed then 34 else math.clamp(math.ceil(bounds.Y) + 4, 22, bodySize * 4 + 6)
	local titleWidth, titleHeight = 0, 0
	if opts.title then
		local shown = if opts.richTitle then string.gsub(opts.title, "<.->", "") else opts.title
		titleWidth = measure(shown, S.titleSize, S.titleFont, 10000).X
		titleHeight = 26
	end
	local textWidth = if fixed then maxWidth else math.min(maxWidth, math.ceil(math.max(bounds.X, titleWidth)) + 8)
	textWidth = math.min(maxWidth, math.max(textWidth, (opts.minWidth or 0) - textX - 20))
	local textHeight = titleHeight + bodyHeight
	local rowHeight = math.max(if opts.title then 58 else 46, textHeight + 12)
	local barHeight = rowHeight + (opts.actionHeight or 0)
	local barWidth = textX + textWidth + 20 + (opts.actionWidth or 0)
	local radius = math.min(math.floor(barHeight / 2), 29)

	local group: CanvasGroup = Base.new("CanvasGroup", {
		Name = "Toast",
		Size = UDim2.fromOffset(barX + barWidth + PAD, barHeight + PAD * 2),
		GroupTransparency = 1,
	}, parent)
	Base.new("Frame", {
		Name = "Shadow",
		Position = UDim2.fromOffset(barX - 3, PAD + 3),
		Size = UDim2.fromOffset(barWidth + 6, barHeight + 4),
		BackgroundColor3 = C.outline,
		BackgroundTransparency = 0.6,
		corner = radius + 2,
	}, group)
	local bar: Frame = Base.new("Frame", {
		Name = "Bar",
		Position = UDim2.fromOffset(barX, PAD),
		Size = UDim2.fromOffset(barWidth, barHeight),
		BackgroundColor3 = C.white,
		corner = radius,
		stroke = { color = C.outline, thickness = 3.5 },
		gradient = { top = family.top, bottom = family.bottom },
		ZIndex = 2,
	}, group)
	Base.new("Frame", {
		Name = "Light",
		Position = UDim2.fromOffset(3, 3),
		Size = UDim2.new(1, -6, 1, -6),
		corner = radius - 3,
		stroke = { color = family.top:Lerp(C.white, 0.65), thickness = 1.8 },
	}, bar)
	Button.icon(opts.icon, iconSize, group, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(barX + math.floor(iconSize * 0.12), PAD + rowHeight / 2 - 1),
		Rotation = -6,
		ZIndex = 4,
	})

	local y = math.floor((rowHeight - textHeight) / 2)
	local title: TextLabel? = nil
	if opts.title then
		title = line(bar, "Title", opts.title, Vector2.new(textX, y), Vector2.new(textWidth, titleHeight),
			S.titleSize, opts.richTitle == true, fixed or titleWidth > maxWidth - 4)
	end
	local body = line(bar, "Text", opts.text, Vector2.new(textX, y + titleHeight), Vector2.new(textWidth, bodyHeight),
		bodySize, false, fixed or bounds.Y > bodySize * 4 + 6)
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
	})
	return group, duration
end

function ToastStyles.isFestive(text: string, kind: string?): boolean
	return ToastStyles.classify(text, kind).festive
end

return ToastStyles
