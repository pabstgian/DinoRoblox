--!nonstrict
--[[
	UIStyle/GrowBand.luau – grünes Band "GROWS WITH YOU!" mit vier wachsenden Balken (22.12.2026, Wunsch des Nutzers).
	Im Gratis-Dino-Fenster (FreeDinoController) und im Bild nach dem Abholen (DinoReveal), damit beide gleich aussehen.

	    GrowBand.new(parent, { text, small, size = UDim2, compact, position?, anchor?, layoutOrder?, zIndex? }) -> Frame
]]

local UI = require(script.Parent:WaitForChild("Kit"))
local colors = UI.Theme.colors

local GrowBand = {}

function GrowBand.new(parent: Instance, opts): Frame
	local z = opts.zIndex or 4
	local box: Frame = UI.new("Frame", {
		Name = "Grow",
		AnchorPoint = opts.anchor,
		Position = opts.position,
		Size = opts.size,
		BackgroundColor3 = colors.white,
		LayoutOrder = opts.layoutOrder,
		ZIndex = z,
		corner = 14,
		stroke = { color = colors.outline, thickness = 3 },
		gradient = { top = Color3.fromHex("6BE36F"), bottom = Color3.fromHex("179645") },
	}, parent)
	local barW = if opts.compact then 6 else 9
	for i = 1, 4 do
		local bar = UI.new("Frame", {
			Name = "Bar",
			AnchorPoint = Vector2.new(0, 1),
			Position = UDim2.new(0, 12 + (i - 1) * (barW + 4), 1, -8),
			BackgroundColor3 = colors.white,
			corner = 3,
			ZIndex = z + 1,
			stroke = { color = colors.outline, thickness = 1.5 },
			gradient = { top = Color3.fromHex("FFF0A0"), bottom = Color3.fromHex("FFB42E") },
		}, box)
		UI.fx.animate(bar, function(now)
			local rise = math.clamp((now % 2.4) * 3 - (i - 1) * 0.6, 0, 1)
			bar.Size = UDim2.new(0, barW, (0.16 + i * 0.145) * (0.35 + 0.65 * rise), 0)
		end)
	end
	local textX = 20 + 4 * (barW + 4)
	local function line(name: string, text: string, y: number, h: number, size: number, color: Color3)
		local label = UI.text({
			Name = name,
			text = text,
			font = "title",
			size = size,
			color = color,
			textStroke = if name == "Big" then 3 else 1.8,
			Position = UDim2.new(0, textX, y, 0),
			Size = UDim2.new(1, -textX - 12, h, 0),
			TextScaled = true,
			TextWrapped = false,
			ZIndex = z + 2,
		}, box)
		UI.new("UITextSizeConstraint", { MaxTextSize = size, MinTextSize = 8 }, label)
	end
	line("Big", opts.text, 0.03, 0.66, 46, Color3.fromHex("FFE45C"))
	line("Small", opts.small, 0.67, 0.28, 20, colors.white)
	return box
end

return GrowBand
