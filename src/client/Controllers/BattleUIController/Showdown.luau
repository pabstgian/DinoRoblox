--!nonstrict
-- Real arena shots. Arena owns CurrentCamera and keeps solving the gameplay view during cuts.
local rivals = require(script.Parent.Rivals)
local Settings = require(script.Parent.Settings)
local TextService = game:GetService("TextService")
local Showdown = {}
Showdown.__index = Showdown

local function speechBubble(parent)
	local white = Color3.fromRGB(255,253,244)
	local ink = Color3.fromRGB(36,26,32)
	local frame = Instance.new("Frame")
	frame.Name = "TrainerSpeech"
	frame.AnchorPoint = Vector2.new(.5,1)
	frame.BackgroundColor3 = white
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.ZIndex = 10
	Instance.new("UICorner",frame).CornerRadius = UDim.new(0,15)
	local border = Instance.new("UIStroke")
	border.Color, border.Thickness, border.Parent = ink,2.5,frame
	local tail = Instance.new("Frame")
	tail.Name = "Tail"
	tail.AnchorPoint = Vector2.new(.5,.5)
	tail.Position = UDim2.fromScale(.5,1)
	tail.Size = UDim2.fromOffset(16,16)
	tail.Rotation = 45
	tail.BorderSizePixel = 0
	tail.BackgroundColor3 = ink
	tail.Parent = frame
	local fill = tail:Clone()
	fill.BackgroundColor3 = white
	fill.Position = UDim2.new(.5,0,1,-3)
	fill.ZIndex = 2
	fill.Parent = frame
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = Settings.fonts.title
	label.TextColor3 = ink
	label.TextWrapped = true
	label.ZIndex = 3
	label.Size = UDim2.new(1,-20,1,-8)
	label.Position = UDim2.fromOffset(10,4)
	label.Parent = frame
	frame.Parent = parent
	return frame,label
end

-- Keep each rival's place in the rotation across rematches in this client session.
local lastCall = {}
local function nextCall(id, lines)
	local index = (lastCall[id] or 0) % #lines + 1
	lastCall[id] = index
	return lines[index]
end

function Showdown.new(root, state, ref)
	local frame,label = speechBubble(root)
	return setmetatable({ref=ref, id=state.trainer.id, style=rivals[state.trainer.id], start=state.startAt,
		seen={}, nextLine=state.startAt, bubble=frame, label=label},Showdown)
end

function Showdown:cue(key)
	if not self.seen[key] and not self.cut then self.pending = key end
end

function Showdown:ultimate(now, impactAt)
	local seconds = math.min(1.48,impactAt-now-1.04)
	if seconds < .36 then return false end
	self.pending,self.untilTime = nil,nil
	self.cut = {
		at = os.clock(), duration = seconds, split = .58 + math.abs(self.style.shot[7])*.003,
		line = nextCall(self.id, self.style.ult),
	}
	self.nextLine = now+3
	return true
end

function Showdown:cancel()
	if self.cut then
		for _, item in self.cut.effects or {} do item:Destroy() end
	end
	self.cut = nil
	self.bubble.Visible = false
end

-- Light gathers around the commanding hand. Three tapered arcs carry it to the dinosaur.
function Showdown:charge(avatar)
	local cut = self.cut
	local right = self.style.shot[1] < 0
	local hand = if right then avatar.model.RightHand else avatar.model.LeftHand
	local light = Instance.new("PointLight")
	light.Color = self.style.colors.gem
	light.Range,light.Brightness,light.Parent = 7,0,hand
	cut.effects,cut.ribbons,cut.hand,cut.light = {light},{},hand,light
	for i=1,3 do
		local a,b = Instance.new("Attachment"),Instance.new("Attachment")
		a.Parent,b.Parent = hand,hand
		local beam = Instance.new("Beam")
		beam.Attachment0,beam.Attachment1 = a,b
		beam.Color = ColorSequence.new(if i==1 then self.style.colors.trim else self.style.colors.gem, self.style.colors.accent)
		beam.FaceCamera,beam.LightEmission,beam.Segments = true,.86,18
		beam.Width0,beam.Width1 = 0,0
		beam.Parent = a
		table.insert(cut.effects,a)
		table.insert(cut.effects,b)
		table.insert(cut.ribbons,beam)
	end
end

local function sendEnergy(cut,actor,p,split,shot)
	if not cut.hand then return end
	local send = math.clamp((p-split+.05)*3.6,0,1)
	local hand = cut.hand.Position
	local target = actor.root.Position + Vector3.yAxis*actor.size.Y*.52
	local reach = (target-hand).Magnitude
	local pulse = math.min(p*5,1,(1-p)*5)
	cut.light.Brightness = pulse*2.5
	for i,beam in cut.ribbons do
		local angle = i*math.pi*2/3 + p*math.sign(shot[1])*10
		local radial = Vector3.new(0,math.sin(angle),math.cos(angle))
		local arc = radial*(1.35+reach*.18*send)
		local start = hand + radial*(1-send)*.45
		local finish = hand:Lerp(target,send) - radial*(1-send)*.44
		local a,b = beam.Attachment0,beam.Attachment1
		a.WorldPosition,b.WorldPosition = start,finish
		a.WorldAxis = (arc+Vector3.xAxis*.65).Unit
		b.WorldAxis = (-arc+Vector3.xAxis*.65).Unit
		beam.CurveSize0,beam.CurveSize1 = arc.Magnitude,arc.Magnitude
		beam.Width0 = pulse*(.125+.25*send)
		beam.Width1 = pulse*(.025+.05*send)
	end
end

-- Each rival's pose and camera path come from the same shot definition.
-- Keep the camera on the arena side of the trainer and outside the attacking dino.
function Showdown:direct(arena, clock)
	local cut = self.cut
	if not cut then return false end
	local p = (clock-cut.at)/cut.duration
	local avatar, actor = arena.avatars[self.ref], arena.actors[self.ref]
	if p >= 1 or not actor or not avatar then self:cancel() return false end
	local cam = arena.camera
	local shot = self.style.shot
	local split = cut.split
	sendEnergy(cut,actor,p,split,shot)
	local focus,eye,roll,fov
	if p < split then
		local t = math.max(0,p/split)
		local root = avatar.model:GetPivot()
		local scale = avatar.model:GetScale()
		local sweep = (1-t)^2
		local yaw = math.rad(shot[1]*(sweep-.21))
		local pitch = math.rad(shot[2]*sweep-5)
		local axis = root.Rotation*CFrame.Angles(0,yaw,0)*CFrame.Angles(pitch,0,0)
		focus = root.Position + Vector3.yAxis * (1.62-.17*t)*scale
		eye = focus + axis.LookVector*(7.6-1.65*math.sin(math.pi*t))*scale
		roll = shot[3]*(sweep-.45*t)
		fov = 43+4*t
	else
		local t = (p-split)/(1-split)
		local size = actor.size
		local radius = math.max(size.X,size.Y,size.Z*.78,4)
		local angle = math.rad(34+math.abs(shot[1])*.39+22*t)
		local front = actor.basePivot.LookVector
		local side = -actor.basePivot.RightVector
		focus = actor.root.Position + Vector3.yAxis*size.Y*.52 + front*size.Z*.08
		eye = focus + radius*((front*math.cos(angle)+side*math.sin(angle))*(1.66-.24*t)
			+ Vector3.yAxis*(.04-.17*t))
		roll = -shot[3]*(1-t)*.66
		fov = 51-6*t
	end
	cam.FieldOfView = fov
	cam.CFrame = CFrame.lookAt(eye,focus)*CFrame.Angles(0,0,math.rad(roll))
	cam.Focus = CFrame.new(focus)
	return true
end

function Showdown:update(v,now)
	local arena = v.arena
	local avatar = arena.avatars[self.ref]
	if v.warning or v.ended then self:cancel() end
	local cutting = self.cut ~= nil
	if self.cutting ~= cutting then
		self.cutting = cutting
		v.hud.timer.Parent.Visible = not cutting
		v.hud.feedFrame.Visible = not cutting
	end
	v.hud.plateLayer.Visible = not cutting
	v.hud.numbers.Visible = not cutting
	self.bubble.Visible = false
	if not avatar or v.ended or v.vs or v.warning then return end
	if not self.opened and now >= self.start+.45 then
		self.opened = true
		if not self.pending then self:cue("intro") end
	end
	local line
	if cutting then
		if os.clock()-self.cut.at > self.cut.duration*self.cut.split then return end
		line = self.cut.line
	elseif not v.combo:isActive() then
		if self.pending and now>=self.nextLine then
			local key = self.pending
			self.seen[key], self.pending = true,nil
			self.text = self.style[key]
			self.untilTime,self.nextLine = now+2.65,now+5.3
		end
		if self.untilTime and now<self.untilTime then line = self.text end
	end
	if not line then return end
	local cam = arena.camera
	local hat = avatar.model:GetPivot().Position + Vector3.yAxis*(avatar.height-avatar.floor)
	local point,visible = cam:WorldToViewportPoint(hat)
	if not visible then return end
	local size = cam.ViewportSize
	-- 19.12.2026 (Wunsch des Nutzers): Auf dem Handy war die Blase viel zu gross. Kleine Bildschirme: kleinere Schrift,
	-- schmalere Blase, weniger Rand. Tablet und PC bleiben gleich.
	local phone = math.min(size.X,size.Y) < 500
	local fontSize = if phone then (if cutting then 13 else 11)
		else math.clamp(math.round(size.Y*(if cutting then .046 else .032)),15,if cutting then 31 else 22)
	local maxWidth = if phone then math.min(150,math.floor(size.X*.3)) else math.min(280,math.floor(size.X*.42))
	if self.label.Text ~= line or self.label.TextSize ~= fontSize or self.maxWidth ~= maxWidth then
		self.maxWidth = maxWidth
		local bounds = TextService:GetTextSize(line,fontSize,self.label.Font,Vector2.new(maxWidth,200))
		self.label.Text,self.label.TextSize = line,fontSize
		self.bubble.Size = UDim2.fromOffset(bounds.X+(if phone then 18 else 34),bounds.Y+(if phone then 10 else 20))
		self.label.Size = if phone then UDim2.new(1,-10,1,-4) else UDim2.new(1,-20,1,-8)
		self.label.Position = if phone then UDim2.fromOffset(5,2) else UDim2.fromOffset(10,4)
		self.bubble.UICorner.CornerRadius = UDim.new(0,if phone then 9 else 15)
		self.bubble.UIStroke.Thickness = if phone then 1.5 else 2.5
		for _, part in self.bubble:GetChildren() do
			if part.Name == "Tail" then part.Size = if phone then UDim2.fromOffset(9,9) else UDim2.fromOffset(16,16) end
		end
	end
	local half = self.bubble.Size.X.Offset*.5+5
	local x = math.clamp(point.X,half,math.max(half,size.X-half))
	-- 22.12.2026: nicht auf die Trainings-Tafel rechts (erster Kampf), sondern links daneben
	local coach = v.coach and v.coach.frame
	if coach and coach.Visible and x+half > coach.AbsolutePosition.X then
		x = math.max(half,coach.AbsolutePosition.X-half-4)
	end
	self.bubble.Position = UDim2.fromOffset(x,math.max(self.bubble.Size.Y.Offset+5,point.Y-(if phone then 9 else 15)))
	self.bubble.Visible = true
end

return Showdown
