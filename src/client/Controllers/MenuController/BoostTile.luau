--!strict
-- Eine Kachel der aktiven Boosts. Die Leiste vergibt ihre Plätze bei Ablauf neu.
local Kit = require(script.Parent.Parent.Parent.UIStyle.Kit)
local Aura = require(script.Parent.Parent.Parent.UIStyle.Aura)
local BoostInfo = require(script.Parent.BoostInfo)
local Theme = Kit.Theme
local C = Theme.colors
local center = Vector2.new(0.5, 0.5)
local BoostTile = {}

-- Kurze HUD-Titel. Den vollständigen Namen für den Tooltip beibehalten.
local titles: { [string]: string } = {
	pass_TripleOpen = "3× Open",
	pass_AutoOpen = "Auto Open",
	pass_FastOpen = "Turbo Open",
	luckBoost = "Luck",
	potion = "Potion",
	maxLuck = "Max Luck",
	server = "Server",
	CoinPotion = "Geld",
	BonePotion = "Bones",
}
local artwork: { [string]: string } = {
	-- 22.12.2026 (Wunsch des Nutzers): gleiche Bilder wie die Gamepässe im Shop
	pass_TripleOpen = "tripleOpen",
	pass_AutoOpen = "timer",
	pass_FastOpen = "speed",
	server = "luckBoost",
	luckBoost = "luckBoost",
	potion = "luckPotion",
	maxLuck = "limitedStar",
	session = "premiumPass",
	CoinPotion = "coinStack",
}
local palettes: { [string]: { top: Color3, bottom: Color3 } } = {
	luck = Theme.families.green,
	purple = Theme.families.social,
	accent = Theme.buttons.amber,
	info = Theme.buttons.info,
}

local function duration(seconds: number): string
	if seconds < 0 then
		return "Session"
	end
	local s = math.ceil(seconds)
	if s >= 3600 then
		return string.format("%d:%02d:%02d", s // 3600, s // 60 % 60, s % 60)
	end
	return string.format("%d:%02d", s // 60, s % 60)
end

function BoostTile.new(parent: Instance, index: number, size: Vector2, onClick: () -> ())
	local h = size.Y
	local radius = math.round(h * 0.23)
	local frame: TextButton = Kit.new("TextButton", {
		Name = "Boost" .. index,
		Size = UDim2.fromOffset(size.X, h),
		LayoutOrder = index,
		Visible = false,
		ZIndex = 3,
		textStroke = false,
	}, parent)
	frame:SetAttribute("AutoClickSound", false)

	-- Nur die Grafik federt. Die Trefferfläche und ihre Nachbarn bleiben stehen.
	local rim = Kit.new("Frame", {
		Name = "Rim",
		AnchorPoint = center,
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = C.white,
		corner = radius,
		stroke = { color = C.outline, thickness = Theme.stroke.button },
		ZIndex = 3,
	}, frame)
	local edge = Kit.new("UIGradient", { Rotation = 90 }, rim)
	local shine = C.panelTop:Lerp(C.fieldStroke, 0.36)
	Kit.new("Frame", {
		Name = "Face",
		Position = UDim2.fromOffset(2, 2),
		Size = UDim2.new(1, -4, 1, -5),
		BackgroundColor3 = C.white,
		corner = radius - 2,
		gradient = {
			rotation = 24,
			color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, C.panelTop),
				ColorSequenceKeypoint.new(0.32, C.panelTop),
				ColorSequenceKeypoint.new(0.325, shine),
				ColorSequenceKeypoint.new(0.433, shine),
				ColorSequenceKeypoint.new(0.438, C.panelTop),
				ColorSequenceKeypoint.new(1, C.panelBottom),
			}),
		},
		ZIndex = 4,
	}, rim)

	local art = Kit.new("Frame", {
		Name = "Icon",
		AnchorPoint = center,
		Position = UDim2.new(0, math.round(h * 0.54), 0.5, 0),
		Size = UDim2.fromOffset(h, h),
		ZIndex = 5,
	}, rim)
	local light = Aura.glow(art, C.white, 0.65, 5)
	light.Size = UDim2.fromScale(1.6, 1.25)

	local left = math.round(h * 1.12)
	local function line(name: string, font: string, y: number, height: number, ratio: number)
		local fontSize = math.round(h * ratio)
		return Kit.text({
			Name = name, font = font, size = fontSize,
			Position = UDim2.new(0, left, y, 0),
			Size = UDim2.new(1, -left - 10, height, 0),
			TextScaled = true, TextWrapped = false,
			ZIndex = 6,
		}, rim)
	end
	local title = line("Title", "title", 0.086, 0.322, 0.33)
	local time = line("Time", "number", 0.394, 0.515, 0.52)
	local timerSize = time.Size
	local sessionSize = UDim2.new(1, -left - 10, 0.443, 0)
	Kit.fx.interactive(frame, rim, nil)
	frame.Activated:Connect(function()
		Kit.sound("click")
		onClick()
	end)

	local icon: GuiObject? = nil
	local lastArt, lastColor = "", ""
	local function set(boost: BoostInfo.Boost)
		local fallback, color = BoostInfo.look(boost.id)
		local image = artwork[boost.id] or fallback
		if boost.id == "potion" or string.find(boost.id, "^potion:") then -- 20.12.2026: mehrere Tränke gleichzeitig
			local m = tonumber(boost.multiplier) or 2
			image = if m >= 10 then "luckPotion10" elseif m >= 5 then "luckPotion5" else "luckPotion"
		end
		local name = titles[string.match(boost.id, "^[^:]+") or boost.id] or boost.label
		if boost.id == "server" and boost.label == BoostInfo.text("afterglowLabel") then
			name, image, color = "Meteor", "meteor", "accent"
		end
		if image ~= lastArt then
			lastArt = image
			if icon then icon:Destroy() end
			icon = Kit.icon(image, h, art, {
				Name = "Artwork", AnchorPoint = center,
				Position = UDim2.fromScale(0.5, 0.5), ZIndex = 6,
			})
		end
		if color ~= lastColor then
			lastColor = color
			local pair = palettes[color] or palettes.info
			edge.Color = Theme.sequence(pair)
			light.BackgroundColor3 = pair.bottom
			title.TextColor3 = pair.top:Lerp(C.white, 0.18)
		end
		local factor = boost.multiplierText or ""
		local caption = if factor == "" then name else `{name} {factor}`
		if title.Text ~= caption then title.Text = caption end
		if frame:GetAttribute("BoostLabel") ~= boost.label then
			frame:SetAttribute("BoostLabel", boost.label)
		end
		local remaining = tonumber(boost.remaining) or 0
		local clock = duration(remaining)
		if time.Text ~= clock then
			time.Text = clock
			local bounds = if remaining < 0 then sessionSize else timerSize
			if time.Size ~= bounds then time.Size = bounds end
			local tint = if remaining >= 0 and remaining <= 30 then Theme.buttons.deny.top else C.white
			if time.TextColor3 ~= tint then time.TextColor3 = tint end
		end
	end
	return { frame = frame, set = set }
end

return BoostTile
