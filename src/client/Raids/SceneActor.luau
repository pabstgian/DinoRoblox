--!strict
-- Seek an articulated raid dinosaur to server time. The regular animation
-- driver's distance LOD would throttle the whole back row in a wide shot.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local library = Shared:WaitForChild("Animations")
local Rig = require(library:WaitForChild("Rig") :: ModuleScript)
local Clips = require(library:WaitForChild("Actions") :: ModuleScript)
local Gait = require(library:WaitForChild("Locomotion") :: ModuleScript)
local Builder = require(Shared.Modules.DinoBuilder)
local Device = require(Shared.Modules.DeviceMode)
local Models = require(Shared.ModelData)
local Players = game:GetService("Players")
local Actor = {}

local function ramp(x: number, a: number, b: number): number
	local t = math.clamp((x - a) / (b - a), 0, 1)
	return t * t * (3 - 2 * t)
end

local function attach(model: Model, parent: Instance, home: CFrame, seed: number, boss: boolean)
	local rig = assert(Rig.build(model))
	local clips: {[string]: any} = {}
	for _, name in {"Attack", "Special", "Hit", "KO", "Victory", "Roar"} do
		local clip: any = Clips.timing(name, rig)
		clip.side = if boss then -1 else 1
		clips[name] = clip
	end
	rig.seed = seed
	local root = assert(model.PrimaryPart)
	local h = rig.scale * rig.height
	local len = rig.scale * rig.length
	local joint = rig.joints.Head
	local y = h * 0.58
	if joint and joint.motor.Part0 then
		local point = (joint.motor.Part0.CFrame * joint.motor.C0).Position
		y = math.clamp(model:GetPivot():PointToObjectSpace(point).Y, h * 0.33, h * 0.82)
	end
	model:RemoveTag(Builder.Settings.tag)
	model:PivotTo(home)
	model.Parent = parent
	local actor: any = {
		model = model, home = home, height = h, head = home:PointToWorldSpace(Vector3.new(0, y, -len * 0.4)),
		hitAt = -math.huge, guardUntil = 0, chargeAt = -math.huge,
	}

	function actor:step(now: number, elapsed: number)
		rig.time = elapsed + seed
		rig.walkPhase = rig.time * math.pi * 2
		rig.flapPhase = rig.time * rig.P.wingIdleHz * math.pi * 2
		Rig.clear(rig)
		local advance = 0
		local idle = 0.82
		if self.downAt then
			local fall = math.max(0, now - self.downAt)
			Clips.ko(rig, clips.KO, math.min(clips.KO.length, fall), 1)
			advance = -(if boss then 15 else 6) * (1 - (1 - math.min(1, fall / 0.44))^3)
			idle = 0
		elseif self.wonAt then
			Clips.victory(rig, clips.Victory, math.max(0, now - self.wonAt), 1)
			idle = 0.26
		elseif elapsed < 0 then
			local t = elapsed + 3
			if boss then
				local thrust = ramp(t, 0.12, 0.89) * (1 - ramp(t, 1.5, 2.8))
				Clips.roar(rig, clips.Roar, math.clamp((t - 0.44) * 0.84, 0, 2), 1)
				if self.id == "Stormhorn" then
					advance = -12 * (1 - ramp(t, 0.56, 0.92))
					Rig.rot(rig, "Head", thrust, -0.32, 0, 0)
				elseif self.id == "Frostveil" then
					Rig.chain(rig, rig.neck, thrust, 0.07, 0.32 * math.sin(t * 2.6), 0)
				else
					Rig.rot(rig, "Body", thrust, 0.075, 0, 0)
					Rig.rot(rig, "Jaw", thrust, -0.13, 0, 0)
				end
			else
				Clips.roar(rig, clips.Roar, math.clamp((t - 1.6 - seed * 0.035) * 1.9, 0, 2), 0.72)
			end
		else
			local t = now - self.chargeAt
			local heavy = self.heavy
			local wind = if boss then 1.5 elseif heavy then 0.92 else 0.50
			local recovery = if boss then 0.91 else 0.62
			local guard = ramp(self.guardUntil - now, 0, 0.17)
			if t >= -wind and t < recovery then
				local clip = if heavy then clips.Special else clips.Attack
				local k = clip.impact
				local stop = if heavy then 0.065 else 0.034
				local post = math.max(0, (t - stop) / (recovery - stop))
				local sample = if t < 0 then k * (1 + t / wind) else k + (clip.length - k) * post
				local strike = if heavy then Clips.special else Clips.attack
				strike(rig, clip, sample, 1 - ramp(post, 0.80, 1))
				local drive = ramp(t, if boss then -0.36 else -0.25, 0) * (1 - ramp(post, 0.12, 1))
				local body = rig.joints.Body
				if body then
					local limit = rig.length * 0.075
					body.tz = math.clamp(body.tz, -limit, limit)
				end
				if boss then
					advance = drive * (if heavy then 20 else 11)
					Rig.rot(rig, "Head", drive, -0.16, 0, 0)
				else
					-- Fan in along separate lanes, leaving room for other simultaneous attacks.
					advance = drive * (if heavy then 24 else 18)
					Rig.chain(rig, rig.neck, drive, 0.24, 0, 0)
				end
				idle = 0.22
			elseif guard > 0 then
				Rig.move(rig, "Body", guard, 0, -rig.hipH * 0.11, 0)
				Rig.rot(rig, "Head", guard, -0.25, 0, 0)
				Rig.rot(rig, "LegLowerL", guard, -0.35, 0, 0)
				Rig.rot(rig, "LegLowerR", guard, -0.35, 0, 0)
			end
			local hit = now - self.hitAt
			if hit >= 0 and hit < clips.Hit.length then
				local power = if boss then 0.54 elseif guard > 0 then 0.34 else 1
				Clips.hit(rig, clips.Hit, hit, power)
				advance -= 7 * power * ramp(hit, 0, 0.12) * (1 - ramp(hit, 0.12, clips.Hit.length))
			end
		end
		if idle > 0 then Gait.idle(rig, nil, rig.time, idle) end
		local cf = self.home * CFrame.new(0, 0, -advance)
		if self.previous ~= cf then
			root.CFrame = cf
			self.previous = cf
		end
		Rig.apply(rig)
	end
	return actor
end

function Actor.boss(parent: Instance, model: Model, center: Vector3, id: string)
	local actor = attach(model, parent, CFrame.lookAt(center - Vector3.xAxis * 86, center), 0.43, true)
	actor.id = id
	return actor
end

function Actor.player(parent: Instance, p: any, center: Vector3, slot: number, count: number)
	local d = p.team[p.active]
	local data = Models.get(d.id)
	local native = if data then math.max(data.size[1], data.size[2] * 1.33, data.size[3]) else 10
	local model = Builder.build(d.id, {
		scale = 46 / native, variant = d.variant, level = d.level,
		animated = true, anchored = true, detail = if Device.isPhone() then "low" else "full",
		castShadow = not Device.isPhone(),
	})
	local z = (slot - 0.5 * (count + 1)) * (if count == 4 then 36 else 43)
	local pos = center + Vector3.new(45 - math.abs(z) * 0.13, 0, z)
	local home = CFrame.lookAt(pos, center + Vector3.new(-48, 0, z * 0.25))
	local actor = attach(model, parent, home, slot * 1.63, false)
	actor.slot = p.active
	local gui = Instance.new("BillboardGui")
	gui.Name = "RaidPlayer"
	gui.Size = UDim2.fromOffset(116, 21)
	gui.StudsOffsetWorldSpace = Vector3.yAxis * (actor.height + 3.5)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = true
	gui.Parent = model.PrimaryPart
	local tag = Instance.new("TextLabel")
	tag.BackgroundTransparency = 1
	tag.Size = UDim2.fromScale(1, 1)
	tag.Font = Enum.Font.FredokaOne
	tag.TextSize = 15
	local mine = p.userId == Players.LocalPlayer.UserId
	tag.TextColor3 = if mine then Color3.fromRGB(255, 228, 95) else Color3.fromRGB(210, 249, 255)
	tag.Text = if mine then "YOU" else p.name
	tag.TextTruncate = Enum.TextTruncate.AtEnd
	local edge = Instance.new("UIStroke")
	edge.Thickness = 2
	edge.Color = Color3.fromRGB(23, 27, 40)
	edge.Parent = tag
	tag.Parent = gui
	actor.label = gui
	return actor
end

return Actor
