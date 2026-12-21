--!strict
-- Optional presentation attached to BattleUIController's actual raid view.
-- The normal battle owns actors, input, animation markers, HUD and lifetime.
local RunService = game:GetService("RunService")
local ET = require(game:GetService("ReplicatedStorage").Shared.Battle.Events).Type
local Boss = require(script.Parent.Boss)
local Intro = require(script.Parent.SceneCamera)
local RaidFx = require(script.Parent.RaidFx)

local Scene = {}

function Scene.attach(v: any, id: string)
	local arena = v.arena
	local state = v.state
	local ref: number? = nil
	for _, unit in state.order do
		if unit.side ~= state.yourSide then
			ref = unit.ref
			break
		end
	end
	if not ref or not arena.actors[ref] then return nil end
	local actor = arena.actors[ref]
	local scale = math.clamp(actor.size.Z / 155, 0.15, 1.2)
	-- Original cinematic coordinates face +X. The regular arena faces -X.
	local frame = CFrame.new(arena.origin) * CFrame.Angles(0, math.pi, 0)
	local base = actor.basePivot.Position
	local jaw = actor.basePivot:PointToWorldSpace(Vector3.new(0, actor.size.Y * 0.62, -actor.size.Z * 0.39))
	local fx: any = nil
	local intro: any = nil
	local connection: RBXScriptConnection? = nil
	local finished = false
	local dead = false
	local scene = {}

	local function releaseIntro()
		if not intro then return end
		arena.raidIntro = nil
		intro:destroy()
		intro = nil
		if arena.camera == workspace.CurrentCamera and arena.cameraFov then
			arena.camera.FieldOfView = arena.cameraFov
		end
	end

	function scene:destroy()
		if dead then return end
		dead = true
		if connection then connection:Disconnect() end
		releaseIntro()
		if fx then fx:destroy() end
	end

	local function fail(message: any)
		scene:destroy()
		warn("[Raid] Effects disabled", message)
	end

	-- Match the telegraph to each client's current lane order and party width.
	local function party(): (Vector3, number, { Vector3 })
		local low, high = math.huge, -math.huge
		local sum, count = Vector3.zero, 0
		local points = {}
		for _, unit in state.order do
			local member = arena.actors[unit.ref]
			if unit.side == state.yourSide and member and not member.dying then
				local p = member.basePivot.Position
				low = math.min(low, p.Z)
				high = math.max(high, p.Z)
				sum += p + Vector3.yAxis * (member.size.Y * 0.5)
				table.insert(points, p + Vector3.yAxis * (member.size.Y * 0.5))
				count += 1
			end
		end
		if count == 0 then
			return frame:PointToWorldSpace(Vector3.new(32, 12, 0) * scale), scale * 20, points
		end
		local avg = sum / count
		return Vector3.new(avg.X, avg.Y, (low + high) / 2), (high - low) / 2, points
	end

	function scene:event(e: any)
		if dead or finished or e[2] ~= ref then return end
		local kind = e[1]
		if kind == ET.ComboStart then fx:setSkill(e[5]) end -- 21.12.2026: Boss mit mehreren Attacken
		if kind == ET.ComboCancel or kind == ET.KO or kind == ET.Left then
			fx:cancel()
		elseif kind == ET.ComboStart or kind == ET.BlockWarning then
			local at = if kind == ET.ComboStart then e[4] else e[3]
			local heavy = if kind == ET.ComboStart then e[3] else e[4]
			if type(at) == "number" and at > 0 then
				fx:warn(at, heavy == true, jaw, party())
			elseif kind == ET.ComboStart then
				fx:cancel()
			end
		end
	end

	-- Called from Strikes.onSpecial's existing deferred impact callback.
	function scene:impact(attacker: number, isSuper: boolean)
		if dead or finished or attacker ~= ref then return end
		fx:cue("Boss", workspace:GetServerTimeNow(), isSuper, jaw, party())
	end

	function scene:finish(result: any)
		if dead or finished then return end
		finished = true
		releaseIntro()
		fx:cancel()
		if result.forfeited or result.aborted or (result.winnerSide or 0) == 0 then return end
		fx:cue("Result", workspace:GetServerTimeNow() + 0.44, result.won == true, jaw, base)
	end

	local function direct()
		local elapsed = workspace:GetServerTimeNow() - state.startAt
		if elapsed >= -0.12 then
			releaseIntro()
		elseif elapsed >= -3 and arena.camera then
			intro:step(arena.camera, elapsed, arena.cameraFov or arena.camera.FieldOfView)
		end
	end

	local ok, err = pcall(function()
		local info = Boss.info(id)
		fx = RaidFx.new(arena.folder, id, frame, scale)
		if state.startAt - workspace:GetServerTimeNow() > 0.8 then
			intro = Intro.new(id, info, v.worldRoot, frame, scale, jaw)
			arena.raidIntro = function()
				local success, message = pcall(direct)
				if not success then fail(message) end
			end
			fx:cue("Intro", state.startAt - 2.1, true, jaw, base)
		end
		connection = RunService.RenderStepped:Connect(function()
			local success, message = pcall(fx.step, fx, workspace:GetServerTimeNow())
			if not success then fail(message) end
		end)
		v.bin.add(scene)
	end)
	if not ok then
		fail(err)
		return nil
	end
	return scene
end

return Scene
