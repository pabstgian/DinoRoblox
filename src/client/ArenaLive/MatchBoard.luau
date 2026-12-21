--!nonstrict
-- Actual battles already have an animation driver. Only copy its finished poses,
-- without playing tracks, advancing the exhibition, or triggering any sound.
local Display = require(script.Parent.Display)
local Effects = require(script.Parent.Effects)
local Exhibition = require(script.Parent.Exhibition)
local MatchBoard = {}

local function inView(part)
	local camera = workspace.CurrentCamera
	if not camera then return false end
	local delta = camera.CFrame.Position - part.Position
	if delta:Dot(part.CFrame.LookVector) <= 0 or delta.Magnitude > 650 then return false end
	-- Include partially visible edges, even when the screen center is off-camera.
	local p = camera.CFrame:PointToObjectSpace(part.Position)
	local radius = part.Size.Magnitude * 0.5
	local view = camera.ViewportSize
	local h = (radius - p.Z) * math.tan(math.rad(camera.FieldOfView) * 0.5)
	return p.Z < radius and math.abs(p.Y) < h + radius and math.abs(p.X) < h * view.X / math.max(view.Y, 1) + radius
end

local function mirror(source, parent)
	local copy = source:Clone()
	if not copy or not copy.PrimaryPart then
		if copy then copy:Destroy() end
		return nil
	end
	-- DinoBuilder assigns unique joint names. Pair by name, never traversal order.
	local motors, links = {}, {}
	for _, node in source:GetDescendants() do
		if node:IsA("Motor6D") then motors[node.Name] = node end
	end
	for _, tag in copy:GetTags() do copy:RemoveTag(tag) end
	for _, node in copy:GetDescendants() do
		for _, tag in node:GetTags() do node:RemoveTag(tag) end
		if node:IsA("Motor6D") then
			local joint = motors[node.Name]
			if joint then links[node] = joint end
		elseif node:IsA("BasePart") then
			node.CanCollide, node.CanTouch, node.CanQuery, node.CastShadow = false, false, false, false
		elseif node:IsA("LayerCollector") or node:IsA("Highlight") or node:IsA("BaseScript")
			or node:IsA("Sound") or node:IsA("ParticleEmitter") or node:IsA("Light")
			or node:IsA("Beam") or node:IsA("Trail") or node:IsA("Animator") then
			node:Destroy()
		end
	end
	copy.PrimaryPart.Anchored = true
	copy.Parent = parent
	return {model = copy, links = links, size = source:GetExtentsSize()}
end

function MatchBoard.new(arena: Instance, center: Vector3)
	local board = arena:FindFirstChild("Board")
	local part = board and board:FindFirstChild("ArenaScreen", true)
	local copies = {}
	local display, fx
	local at, contact, direction, heavy, knockout, accent = -math.huge, center, Vector3.xAxis, false, false, Color3.new(1,1,1)
	local self = {}

	function self:step(data, now)
		-- A Godly cinematic temporarily takes the actors off the arena floor.
		-- Leave its camera, visibility overrides and animation rig untouched.
		if display then display.gui.Enabled = not data.cinematic end
		if data.cinematic then return end
		if data.impactAt and data.impactAt > at and data.side ~= 0 then
			at, contact = data.impactAt, data.impactPoint
			heavy, knockout = data.reaction >= 0.65, data.knockout
			direction = if data.side == -1 then Vector3.xAxis else -Vector3.xAxis
			accent = if data.side == -1 then data.homeColor else data.awayColor
		end
		if not part or not part.Parent or not inView(part) then return end
		if not data.actors or #data.actors == 0 then return end
		if not display then
			display = Display.new(part, true, center, -Vector3.zAxis)
			fx = Effects.new(display.world, false, true)
			task.defer(Exhibition.backdrop, arena, center, display.scenery)
		end
		for source, actor in copies do
			if not source.Parent or not table.find(data.actors, source) then
				actor.model:Destroy()
				copies[source] = nil
			end
		end

		local height, span = 1, 1
		for _, source in data.actors do
			local root = source.PrimaryPart
			if not source.Parent or not root then continue end
			local actor = copies[source]
			if not actor then
				actor = mirror(source, display.world)
				if not actor then continue end
				copies[source] = actor
			end
			actor.model.PrimaryPart.CFrame = root.CFrame
			for joint, original in actor.links do joint.Transform = original.Transform end
			local p = root.CFrame.Position - center
			local size = actor.size
			height = math.max(height, size.Y + math.abs(p.Z) * 0.4)
			span = math.max(span, (math.abs(p.X) * 2 + math.max(size.X, size.Z)) * (1.1 + math.abs(p.Z) / 220))
		end

		-- Native BattleUI puts the player's side at -X for every mode, raids
		-- included. The broadcast looks along +Z, so the boss appears on the left.
		local score = {phase = "Live", hp = {data.hp[2], data.hp[1]}, attacker = 0}
		display:step(score, {data.titles[2], data.titles[1]}, now, height, span)
		local strip = display.gui.Score
		strip.Left.Health.BackgroundColor3 = data.awayColor
		strip.Right.Health.BackgroundColor3 = data.homeColor
		fx:step(now - at, contact, center.Y, direction, math.clamp(height / 40, 0.12, 1.4), heavy, knockout, accent)
	end

	function self:destroy()
		if fx then fx:destroy() end
		if display then display:destroy() end
		table.clear(copies)
	end

	return self
end

return MatchBoard
