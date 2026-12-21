--!strict
-- Camera-facing world labels. Both layers follow the same shell, even through
-- the local character. The marker on the ground controls interaction range only.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local renderName = "DinosaurrEggProjection"
local EggWorld = {}

-- 19.12.2026 (Wunsch des Nutzers: Ei-Tafel kleiner): Massstab der Tafel, höchster Anteil der Bildhöhe, Knöpfe.
local PANEL_SCALE = 0.7
local PANEL_HEIGHT = 0.35
local BUTTON_SCALE = 0.7

type Row = { screen: ScreenGui, list: Frame, scale: UIScale }
type Target = {
	source: ProximityPrompt | Model,
	marker: Instance?,
	shell: BasePart?,
	model: Model?,
	offset: Vector3,
	radius: number,
	top: number,
	screen: ScreenGui,
	root: Frame,
	scale: UIScale,
	holder: Frame,
	base: number,
	range: number,
	access: Frame?,
	accessScale: UIScale?,
}
local actions: { [Instance]: Row } = {}
local current: Target? = nil

-- A display includes a nest, platform, particles and (on some eggs) a crown.
-- Find the shell once, within this stand only. Egg ids repeat across lobbies.
local function resolve(source: ProximityPrompt | Model, id: string): (BasePart?, Model?, Vector3, number)
	local stand = source.Parent and source.Parent.Parent
	local visual: Instance? = if source:IsA("Model") then source else
		stand and (stand:FindFirstChild("EggModel_" .. id) or stand:FindFirstChild("EggBody", true))
	if not visual then return nil, nil, Vector3.zero, 0 end
	local shell: BasePart? = nil
	for _, obj in visual:GetDescendants() do
		if obj:IsA("BasePart") and (obj.Name:sub(1, 4) == "Egg_" or obj.Name == "EggShell") then
			if not shell or obj.Size.Y > shell.Size.Y then shell = obj end
		end
	end
	if shell then
		return shell, nil, Vector3.zero, shell.Size.Y / 2
	end
	if visual:IsA("Model") then
		local cf, size = visual:GetBoundingBox()
		return nil, visual, visual:GetPivot():PointToObjectSpace(cf.Position), size.Y / 2
	end
	if visual:IsA("BasePart") then return visual, nil, Vector3.zero, visual.Size.Y / 2 end
	return nil, nil, Vector3.zero, 0
end

local function inReach(t: Target): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or not t.source:IsDescendantOf(workspace) then return false end
	local source, marker = t.source, t.marker
	if source:IsA("ProximityPrompt") then
		if not source.Enabled or not marker or source.Parent ~= marker then return false end
		local pos = if marker:IsA("Attachment") then marker.WorldPosition
			elseif marker:IsA("PVInstance") then marker:GetPivot().Position else nil
		return pos ~= nil and (root.Position - pos).Magnitude <= source.MaxActivationDistance
	end
	local d = source:GetPivot().Position - root.Position
	return d.X*d.X + d.Z*d.Z <= t.range*t.range and math.abs(d.Y) <= t.range
end

local function display(t: Target, visible: boolean)
	if t.screen.Enabled ~= visible then t.screen.Enabled = visible end
	local row = t.marker and actions[t.marker]
	if row and row.screen.Enabled ~= visible then row.screen.Enabled = visible end
	if playerGui:GetAttribute("DinosaurrEggPreview") ~= visible then
		playerGui:SetAttribute("DinosaurrEggPreview", visible)
	end
end

-- The hatch prompt and Auto Open have different owners and lifetimes. Lay
-- them out as a single row only while the primary prompt is present.
local function positionActions(t: Target, lower: Vector3, panelBottom: number, viewport: Vector2)
	local row = t.marker and actions[t.marker]
	local access, extraScale = t.access, t.accessScale
	if not row or not row.list.Visible then
		if extraScale then extraScale.Scale = 0 end
		return
	end
	local primaryWidth = row.list.Size.X.Offset
	local extraWidth = if access and access.Visible then access.Size.X.Offset + 10 else 0
	local scale = math.min(math.clamp(t.base * BUTTON_SCALE, if viewport.Y < 500 then 0.7 else 0.66, 0.92), viewport.X * 0.9 / (primaryWidth + extraWidth))
	row.scale.Scale = scale
	local half = row.list.Size.Y.Offset * scale / 2
	local y = math.max(panelBottom + half + 10, lower.Y + 7 * scale)
	row.list.Position = UDim2.fromOffset(lower.X - extraWidth * scale / 2, y)
	if access and extraScale then
		extraScale.Scale = scale
		access.Position = UDim2.fromOffset(lower.X + (primaryWidth + 10) * scale / 2, y)
	end
end

local function project()
	local t, camera = current, workspace.CurrentCamera
	if not t then return end
	if not camera or not t.holder.Visible or playerGui:GetAttribute("DinosaurrOverlayQuiet")
		or player:GetAttribute("InBattle") or not inReach(t) then
		display(t, false)
		return
	end
	local shell, model = t.shell, t.model
	local center: Vector3
	if shell and shell:IsDescendantOf(workspace) then
		center = shell.Position
	elseif model and model:IsDescendantOf(workspace) then
		center = model:GetPivot():PointToWorldSpace(t.offset)
	else
		display(t, false)
		return
	end
	local point, onScreen = camera:WorldToViewportPoint(center)
	if not onScreen or point.Z <= 0 then
		display(t, false)
		return
	end

	-- The anchor is never clamped to the viewport. Resolve it after the camera
	-- moves and keep the interactive area below the shell, away from the cards.
	local viewport = camera.ViewportSize
	local upper = camera:WorldToViewportPoint(center + Vector3.yAxis * t.top)
	local lower = camera:WorldToViewportPoint(center - Vector3.yAxis * t.radius)
	local width, height = t.holder.Size.X.Offset, t.holder.Size.Y.Offset
	local y = upper.Y - 10 * t.base
	local fit = math.min(t.base * PANEL_SCALE, viewport.X * 0.88 / width, viewport.Y * PANEL_HEIGHT / height)
	-- When looking steeply down, trade some headroom for a smaller panel.
	-- Only move within the upper half of the shell. The screen edge is never an anchor.
	local notice = tonumber(playerGui:GetAttribute("DinosaurrMeteorInset")) or 0
	if playerGui:GetAttribute("DinosaurrAnnouncementActive") then
		notice = math.max(notice, if viewport.Y < 500 then 82 else 126)
	end
	local ideal = height * fit
	local gap = if viewport.Y < 500 then 10 else 24
	local shortage = math.max(0, notice + gap + ideal - y)
	local room = math.max(0, point.Y - y) * 0.94
	local shrink = math.min(ideal * 0.32, math.max(shortage * 0.4, shortage - room))
	local size = (ideal - shrink) / height
	-- Keep a little vertical motion during the transition. No edge pinning.
	y += math.min(room, (shortage - shrink) * 0.91)
	t.root.Position = UDim2.fromOffset(upper.X, y)
	t.scale.Scale = size
	positionActions(t, lower, y, viewport)
	display(t, true)
end

function EggWorld.bindActions(marker: Instance, screen: ScreenGui, list: Frame): () -> ()
	local scale = Instance.new("UIScale")
	scale.Parent = list
	local row = { screen = screen, list = list, scale = scale }
	actions[marker] = row
	return function()
		if actions[marker] == row then actions[marker] = nil end
		screen.Enabled = false
	end
end

function EggWorld.isActive(marker: Instance): boolean
	local t = current
	return t ~= nil and t.marker == marker and t.screen.Enabled and inReach(t)
end

function EggWorld.clear()
	if current then
		RunService:UnbindFromRenderStep(renderName)
		display(current, false)
		current = nil
	end
end

function EggWorld.follow(source: ProximityPrompt | Model, id: string, screen: ScreenGui, root: Frame,
	scale: UIScale, holder: Frame, base: number, range: number?, access: Frame?)
	if current and current.source == source then
		current.base = base
		project()
		return
	end
	EggWorld.clear()
	local shell, model, offset, radius = resolve(source, id)
	-- Use the shell group's upper edge so crowns and horns have room.
	local top = radius
	local body = shell and shell:FindFirstAncestor("EggBody")
	if shell and body and body:IsA("Model") then
		local cf, size = body:GetBoundingBox()
		top = math.max(top, cf.Position.Y + size.Y / 2 - shell.Position.Y)
	end
	current = {
		source = source, marker = if source:IsA("ProximityPrompt") then source.Parent else nil,
		shell = shell, model = model, offset = offset, radius = radius, top = top,
		access = access, accessScale = if access then access:FindFirstChildOfClass("UIScale") else nil,
		screen = screen, root = root, scale = scale, holder = holder, base = base, range = range or 0,
	}
	project()
	RunService:BindToRenderStep(renderName, Enum.RenderPriority.Camera.Value + 1, project)
end

return EggWorld
