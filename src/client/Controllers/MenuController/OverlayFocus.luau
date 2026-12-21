--!strict
-- Die Uhren laufen auch mit offenem Menü weiter. Nur die Anzeigen im Park
-- pausieren. Fenster der alten und neuen UI können gleichzeitig abblenden.
local Players = game:GetService("Players")
local TopLift = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("TopLift") :: ModuleScript) :: any
local NOTICE_SCALE: number = require(script.Parent.Parent.Parent:WaitForChild("UI"):WaitForChild("NoticeScale") :: ModuleScript) :: any

local function observeChildren(parent: Instance, added: (Instance) -> ())
	parent.ChildAdded:Connect(added)
	for _, child in parent:GetChildren() do
		added(child)
	end
end

local function start()
	local player = Players.LocalPlayer
	local gui = player:WaitForChild("PlayerGui")
	local blockers: { [Instance]: boolean } = {}
	local function refresh()
		local quiet = player:GetAttribute("InBattle") == true
			or player:GetAttribute("BattleViewOpen") == true
			or next(blockers) ~= nil
		if gui:GetAttribute("DinosaurrOverlayQuiet") ~= quiet then
			gui:SetAttribute("DinosaurrOverlayQuiet", quiet)
		end
	end

	-- Überwache nur die Wurzel der jeweiligen Ebene, nie Karten oder 3D-Modelle.
	local function watch(node: Instance, screen: ScreenGui, shown: () -> boolean)
		local function sync()
			blockers[node] = if node.Parent and screen.Enabled and shown() then true else nil
			refresh()
		end
		local enabled = screen:GetPropertyChangedSignal("Enabled"):Connect(sync)
		if node:IsA("GuiObject") then
			node:GetPropertyChangedSignal("Visible"):Connect(sync)
		end
		node.Destroying:Once(function()
			enabled:Disconnect()
			blockers[node] = nil
			refresh()
		end)
		sync()
	end

	local function watchLayer(layer: Instance, screen: ScreenGui)
		observeChildren(layer, function(window)
			if window:IsA("GuiObject") then
				watch(window, screen, function() return window.Visible end)
			end
		end)
	end

	local function hints(root: Instance)
		-- Der Platz für Toasts richtet sich nach tatsächlich sichtbaren Ansagen.
		local function layout()
			local announcement = gui:GetAttribute("DinosaurrMeteorHeadline") or gui:GetAttribute("DinosaurrAnnouncementActive")
				or gui:GetAttribute("DinosaurrPortalGuide")
			-- 19.12.2026: Meldungen beginnen in der freien Mitte der Roblox-Leiste (UI/TopLift), Ansagen ebenso.
			local lift = TopLift.get()
			local header = if announcement then (tonumber(gui:GetAttribute("DinosaurrMeteorInset")) or 100 - lift) else -lift
			local reserved = header + (tonumber(gui:GetAttribute("DinosaurrDrawInset")) or 0)
			reserved = math.max(reserved, tonumber(gui:GetAttribute("DinosaurrTutorialInset")) or -lift)
			if root:IsA("Frame") then
				root.Position = UDim2.fromOffset(0, reserved)
			end
		end
		for _, attr in { "DinosaurrMeteorHeadline", "DinosaurrMeteorInset", "DinosaurrAnnouncementActive", "DinosaurrDrawInset",
			"DinosaurrPortalGuide", "DinosaurrTutorialInset" } do
			local signal = gui:GetAttributeChangedSignal(attr):Connect(layout)
			root.Destroying:Once(function() signal:Disconnect() end)
		end
		-- 19.12.2026 (Wunsch des Nutzers): Meldungsstapel etwas kleiner (UI/NoticeScale)
		local function shrink(container: Instance)
			if container.Name == "ToastContainer" and not container:FindFirstChild("NoticeScale") then
				local scale = Instance.new("UIScale")
				scale.Name = "NoticeScale"
				scale.Scale = NOTICE_SCALE
				scale.Parent = container
			end
		end
		root.DescendantAdded:Connect(shrink)
		for _, container in root:GetDescendants() do
			shrink(container)
		end
		local screen = root:FindFirstAncestorOfClass("ScreenGui")
		if screen then
			screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(layout)
		end
		layout()
	end

	observeChildren(gui, function(screen)
		if not screen:IsA("ScreenGui") then return end
		local name = screen.Name
		if name == "DrawReveal" or name == "DrawPortal" then
			watch(screen, screen, function() return true end)
		elseif name == "DrawOdds" then
			-- Der Screen bleibt geladen, auch wenn die Chancen geschlossen sind.
			observeChildren(screen, function(window)
				if window.Name == "OddsBackdrop" and window:IsA("GuiObject") then
					watch(window, screen, function() return window.Visible end)
				end
			end)
		elseif name == "UIStyle_hud" or name == "UIStyle_menus" or name == "UIStyle_dialogs"
			or name == "DinoMenus" or name == "DinoToasts" or name == "UIStyle_battle" then
			observeChildren(screen, function(root)
				if root.Name ~= "Root" or not root:IsA("Frame") then return end
				if name == "UIStyle_hud" then
					watch(root, screen, function() return not root.Visible end)
				elseif name == "DinoToasts" then
					hints(root)
				elseif name == "DinoMenus" then
					observeChildren(root, function(layer)
						if layer.Name == "windows" or layer.Name == "overlay" then
							watchLayer(layer, screen)
						end
					end)
				else
					observeChildren(root, function(window)
						if window:IsA("GuiObject") and (window.Name == "Dim" or window.Name:sub(1, 6) == "Panel_"
							or window.Name == "TraitPick" or name == "UIStyle_battle") then
							watch(window, screen, function() return window.Visible end)
						end
					end)
				end
			end)
		end
	end)
	for _, attr in { "InBattle", "BattleViewOpen" } do
		player:GetAttributeChangedSignal(attr):Connect(refresh)
	end
	refresh()
end

return start
