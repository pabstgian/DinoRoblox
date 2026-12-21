--!strict
-- Raid controls share the battle menu's color ramps, lettering and outlines.
local Theme = require(script.Parent.Parent.UIStyle.Theme)
local C = Theme.colors
local Kit = { C = C, ramps = Theme.buttons, families = Theme.families }

function Kit.round(node: GuiObject, radius: number, line: number?)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = node
	if line then
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Thickness = line
		stroke.Color = C.outline
		stroke.Parent = node
	end
end

function Kit.tint(node: GuiObject, ramp: {top: Color3, bottom: Color3})
	local gradient = node:FindFirstChildOfClass("UIGradient") or Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(ramp.top, ramp.bottom)
	gradient.Rotation = 90
	gradient.Parent = node
	node.BackgroundColor3 = C.white
end

function Kit.box(parent: Instance, name: string, x: number, y: number, w: number, h: number, color: Color3?, radius: number?, line: number?): Frame
	local box = Instance.new("Frame")
	box.Name = name
	box.Size = UDim2.fromOffset(w, h)
	box.Position = UDim2.fromOffset(x, y)
	box.BorderSizePixel = 0
	box.BackgroundColor3 = color or C.white
	box.BackgroundTransparency = if color then 0 else 1
	if radius then Kit.round(box, radius, line) end
	box.Parent = parent
	return box
end

function Kit.text(parent: Instance, name: string, value: string, x: number, y: number, w: number, h: number, size: number, color: Color3?): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.Size = UDim2.fromOffset(w, h)
	label.Position = UDim2.fromOffset(x, y)
	label.BackgroundTransparency = 1
	label.Font = Theme.fonts.title
	label.TextScaled = true
	label.Text = value
	label.TextColor3 = color or C.white
	label.AutoLocalize = false
	local cap = Instance.new("UITextSizeConstraint")
	cap.MaxTextSize = size
	cap.Parent = label
	if color ~= C.textOnLight then
		local edge = Instance.new("UIStroke")
		edge.Color = C.outline
		edge.Thickness = math.clamp(size * 0.092, 1.6, 3.6)
		edge.Parent = label
	end
	label.Parent = parent
	return label
end

function Kit.button(parent: Instance, name: string, text: string, x: number, y: number, w: number, h: number, ramp: any, click: () -> ())
	local button = Instance.new("TextButton")
	button.Name = name
	button.Text = ""
	button.Size = UDim2.fromOffset(w, h)
	button.Position = UDim2.fromOffset(x, y)
	Kit.round(button, 12, 3)
	Kit.tint(button, ramp)
	local lip = Kit.box(button, "Shine", 6, 4, w - 12, 5, C.white, 4)
	lip.BackgroundTransparency = 0.63
	local title = Kit.text(button, "Title", text, 6, 3, w - 12, h - 6, math.min(28, math.floor(h * 0.58)))
	title.ZIndex = 2
	button.Activated:Connect(click)
	button.Parent = parent
	local current = ramp
	local function set(value: string, tone: any, active: boolean)
		button.Interactable = active
		if current ~= tone then
			Kit.tint(button, tone)
			current = tone
		end
		title.Text = value
	end
	return { node = button, set = set }
end

function Kit.pin(parent: Instance, name: string, w: number, h: number, x: number, y: number, scale: number)
	local holder = Kit.box(parent, name, 0, 0, w, h)
	holder.AnchorPoint = Vector2.new(x, y)
	holder.Position = UDim2.fromScale(x, y)
	local s = Instance.new("UIScale")
	s.Scale = scale
	s.Parent = holder
	return holder
end

return Kit
