--!strict
-- Shared layout units. The window applies one UIScale to all pages.
local images = require(game:GetService("ReplicatedStorage").Shared.Config.UiIcons).assetIds
local hex = Color3.fromHex
local UI = {}
local colors = {
	bg = hex("101620"), panel = hex("1B2536"), raised = hex("26344A"), line = hex("35455E"),
	text = hex("F6FAFF"), muted = hex("B1C2D9"), accent = hex("29DDCC"), blue = hex("3669DD"),
	teal = hex("087F77"), green = hex("83EEB0"), gold = hex("FFCE67"), red = hex("CB465F"),
}
UI.colors = colors

local function place(obj: GuiObject, x: number, y: number, w: number, h: number)
	obj.Position = UDim2.fromOffset(x, y)
	obj.Size = UDim2.fromOffset(w, h)
	obj.BorderSizePixel = 0
end

function UI.round(obj: GuiObject, radius: number): UICorner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = obj
	return corner
end

function UI.stroke(obj: GuiObject, color: Color3, thickness: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = color
	stroke.Thickness = thickness or 1
	stroke.Parent = obj
	return stroke
end

function UI.gradient(obj: GuiObject, top: Color3, bottom: Color3): UIGradient
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(top, bottom)
	gradient.Rotation = 90
	gradient.Parent = obj
	return gradient
end

function UI.box(parent: Instance, x: number, y: number, w: number, h: number, color: Color3, radius: number?, line: Color3?): Frame
	local frame = Instance.new("Frame")
	place(frame, x, y, w, h)
	frame.BackgroundColor3 = color
	if radius and radius > 0 then UI.round(frame, radius) end
	if line then UI.stroke(frame, line) end
	frame.Parent = parent
	return frame
end

function UI.text(parent: Instance, text: string, x: number, y: number, w: number, h: number, size: number,
	color: Color3?, bold: boolean?, align: Enum.TextXAlignment?): TextLabel
	local label = Instance.new("TextLabel")
	place(label, x, y, w, h)
	label.BackgroundTransparency = 1
	label.Font = if bold == false then Enum.Font.GothamMedium else Enum.Font.GothamBold
	label.TextColor3 = color or colors.text
	label.TextSize = size
	label.TextXAlignment = align or Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Text = text
	label.Parent = parent
	return label
end

function UI.button(parent: Instance, text: string, x: number, y: number, w: number, h: number,
	color: Color3, callback: () -> (), size: number?): TextButton
	local button = Instance.new("TextButton")
	place(button, x, y, w, h)
	button.BackgroundColor3 = color
	button.Font = Enum.Font.GothamBold
	button.TextColor3 = colors.text
	button.TextSize = size or 14
	button.Text = text
	UI.round(button, 9)
	button.Activated:Connect(callback)
	button.Parent = parent
	return button
end

function UI.input(parent: Instance, placeholder: string, x: number, y: number, w: number, h: number, initial: string?): TextBox
	local input = Instance.new("TextBox")
	place(input, x, y, w, h)
	input.BackgroundColor3 = hex("0C121D")
	input.ClearTextOnFocus = false
	input.Font = Enum.Font.GothamMedium
	input.TextColor3 = colors.text
	input.TextSize = 14
	input.TextXAlignment = Enum.TextXAlignment.Left
	input.Text = initial or ""
	input.PlaceholderText = placeholder
	input.PlaceholderColor3 = colors.muted
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = input
	UI.round(input, 8)
	local line = UI.stroke(input, colors.line)
	input.Focused:Connect(function() line.Color = colors.accent end)
	input.FocusLost:Connect(function() line.Color = colors.line end)
	input.Parent = parent
	return input
end

function UI.icon(parent: Instance, key: string, x: number, y: number, size: number): ImageLabel
	local image = Instance.new("ImageLabel")
	place(image, x, y, size, size)
	image.BackgroundTransparency = 1
	image.Image = images[key] or ""
	image.ScaleType = Enum.ScaleType.Fit
	image.Parent = parent
	return image
end

return UI
