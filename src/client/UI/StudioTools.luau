--!strict
-- Nur Studio. Die Testwerkzeuge benutzen den freien Teil der Roblox-Leiste.
local function mount(button: TextButton, window: Frame, kind: string)
	local attacks = kind == "Attacks"
	local gui = game:GetService("Players").LocalPlayer:WaitForChild("PlayerGui")
	local bar = Instance.new("ScreenGui")
	bar.Name = "DinosaurrTools_" .. kind
	bar.ResetOnSpawn = false
	bar.DisplayOrder = 62
	bar.ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets
	bar.Parent = gui
	button.AnchorPoint = Vector2.new(0, 0.5)
	button.Position = UDim2.new(0, if attacks then 65 else 6, 0.5, 0)
	button.Size = UDim2.fromOffset(if attacks then 78 else 52, 28)
	button.BackgroundColor3 = Color3.fromRGB(20, 23, 41)
	button.BackgroundTransparency = 0.18
	button.BorderSizePixel = 0
	button.Font = Enum.Font.FredokaOne
	button.TextSize = 14
	button.TextColor3 = Color3.fromRGB(230, 242, 255)
	button.Text = if attacks then "Angriffe" else "Test"
	local corner = button:FindFirstChildOfClass("UICorner") or Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = button
	button.Parent = bar
	local flags = { "DinosaurrOverlayQuiet", "DinosaurrEggPreview", "DinosaurrMeteorHeadline",
		"DinosaurrAnnouncementActive", "DinosaurrPortalGuide" }
	local function refresh()
		local visible = true
		for _, flag in flags do
			if gui:GetAttribute(flag) then visible = false break end
		end
		button.Visible = window.Visible or visible
	end
	for _, flag in flags do
		local signal = gui:GetAttributeChangedSignal(flag):Connect(refresh)
		bar.Destroying:Once(function() signal:Disconnect() end)
	end
	window.Destroying:Once(function() bar:Destroy() end)
	window:GetPropertyChangedSignal("Visible"):Connect(refresh)
	refresh()
end

return mount
