--!nonstrict
-- Scores belong to the server. This module only draws an event once its result arrives.
local TS = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Look = require(script.Parent.BattleLook)
local Fx = {}
local white, ink = Color3.new(1,1,1), Color3.fromHex("090811")
local center = Vector2.new(.5,.5)
local function tween(target, duration, props, easing, delay)
	local anim = TS:Create(target,TweenInfo.new(duration,easing or Enum.EasingStyle.Quad,Enum.EasingDirection.Out,0,false,delay or 0),props)
	anim:Play()
	return anim
end

local function frame(parent,name,z)
	local f = Instance.new("Frame")
	f.Name,f.ZIndex,f.AnchorPoint = name,z,center
	f.BorderSizePixel,f.BackgroundTransparency = 0,1
	f.Position = UDim2.fromScale(.5,.5)
	f.Parent = parent
	return f
end

local function typeLine(parent, text, size, color, y, z)
	local l = Instance.new("TextLabel")
	l.Name = "Score"
	l.BackgroundTransparency,l.TextColor3,l.Text = 1,white,text
	l.AnchorPoint,l.Position = center,UDim2.new(.5,0,.5,y)
	l.Size,l.TextSize,l.ZIndex = UDim2.new(1,0,0,math.ceil(size*1.3)),size,z
	Look.type(l,math.clamp(size*.098,2.5,6))
	local grad = Instance.new("UIGradient")
	grad.Rotation = 90
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0,color:Lerp(white,.65)),
		ColorSequenceKeypoint.new(.47,color),
		ColorSequenceKeypoint.new(1,color:Lerp(ink,.16)),
	})
	grad.Parent,l.Parent = l,parent
	return l
end

-- Brief radial strokes and flying square chips. All are local to the event.
local function burst(group, tint, size, big)
	local count = if big then 12 else 6
	for i=1,count do
		local angle = 360*i/count+13
		local dir = Vector2.new(math.cos(math.rad(angle)),math.sin(math.rad(angle)))
		local streak = i%2==0
		local distance = size*(if streak then 1.67 else 1.28)
		local bit = frame(group,"Shard",1)
		bit.BackgroundTransparency = 0
		bit.BackgroundColor3 = if i%3==0 then white else tint
		bit.Rotation = angle
		bit.Size = UDim2.fromOffset(if streak then size*.72 else size*.19,if streak then 4 else size*.19)
		bit.Position = UDim2.new(.5,dir.X*size*.28,.5,dir.Y*size*.22)
		tween(bit,if streak then .25 else .41,{
			Position=UDim2.new(.5,dir.X*distance,.5,dir.Y*distance*.81),
			Size=UDim2.fromOffset(1,1), Rotation=if streak then angle else angle+116,
			BackgroundTransparency=1,
		})
	end
end

local function scaleFactor()
	local v = workspace.CurrentCamera.ViewportSize
	return math.clamp(math.min(v.X,v.Y)/800,.68,1.36)
end

-- Independent axes allow the second number to rise while the first is still readable.
local function stamp(parent, point, text, color, px, tag, emphasis, side, life, rise, z)
	if parent.Parent==nil then return end
	local k = scaleFactor()
	local width = math.max(px*2.6,math.min(420,(utf8.len(text) or #text)*px*.64+16))
	local bounds = parent.AbsoluteSize
	local pad = math.min(width*k*.5+12,bounds.X*.48)
	local x = math.clamp(point.X,pad,math.max(pad,bounds.X-pad))
	local y = math.max(point.Y,(rise*.65+px)*k)
	local anchor = frame(parent,"CombatPop",z)
	anchor.Size = UDim2.fromOffset(width,px*1.8)
	anchor.Position = UDim2.fromOffset(x,y)
	local group = frame(anchor,"Punch",1)
	group.Size = UDim2.fromScale(1,1)
	group.Rotation = side*11
	local scale = Instance.new("UIScale",group)
	scale.Scale = k*.38
	if emphasis then burst(group,color,px,emphasis==2) end
	local label = typeLine(group,text,px,color,0,4)
	if tag then typeLine(group,tag,math.max(18,px*.44),white,-px*.71,5) end
	if width>=420 then
		local limit = Instance.new("UITextSizeConstraint",label)
		limit.MaxTextSize = px
		label.TextScaled = true
	end
	tween(scale,.095,{Scale=k*(if emphasis then 1.22 else 1.10)})
	task.delay(.10,function()
		if scale.Parent then tween(scale,.13,{Scale=k}) end
	end)
	tween(group,.2,{Rotation=side*3},Enum.EasingStyle.Back)
	tween(anchor,.22,{Position=UDim2.fromOffset(x+side*7*k,y-rise*k*.58)},Enum.EasingStyle.Quart)
	task.delay(.23,function()
		if not anchor.Parent then return end
		tween(anchor,life-.23,{Position=UDim2.fromOffset(x+side*15*k,y-rise*k)},Enum.EasingStyle.Linear)
	end)
	task.delay(life-.17,function()
		if not anchor.Parent then return end
		tween(scale,.16,{Scale=k*.7})
		for _,child in group:GetDescendants() do
			if child:IsA("TextLabel") then tween(child,.15,{TextTransparency=1})
			elseif child:IsA("UIStroke") then tween(child,.15,{Transparency=1}) end
		end
	end)
	Debris:AddItem(anchor,life+.025)
	return group
end

function Fx.hit(hud,ref,point,text,color,size,tag,emphasis)
	hud.popLanes = hud.popLanes or {}
	local stack = hud.popLanes[ref] or {}
	hud.popLanes[ref] = stack
	local side = if hud.state.units[ref].side==hud.state.yourSide then -1 else 1
	local k = scaleFactor()
	local p = point + Vector2.new(side*math.max(115,167*k),27*k)
	local group = stamp(hud.numbers,p,text,color,size,tag,emphasis,side,if emphasis then .88 else .68,65,32)
	if not group then return end
	-- Make room for each incoming hit, even when several arrive in one network packet.
	local lift = size*(if tag then 1.28 else .68)
	for i=#stack,1,-1 do
		local item = stack[i]
		if not item.view.Parent then
			table.remove(stack,i)
		end
	end
	if #stack>=3 then
		local oldest = table.remove(stack)
		oldest.view.Parent:Destroy()
	end
	for i,item in stack do
		lift += .65*item.size + 5
		tween(item.view,.115,{Position=UDim2.new(.5,side*12*i*k,.5,-lift*k)})
		lift += item.size*(if item.tag then 1.28 else .68)
	end
	table.insert(stack,1,{view=group,size=size,tag=tag})
end

function Fx.text(parent,point,text,color,size)
	stamp(parent,point,text,color,size,nil,nil,-1,.9,49,33)
end

function Fx.rating(parent,circle,text,grade)
	local pos = Vector2.new(circle.x*parent.AbsoluteSize.X,circle.y*parent.AbsoluteSize.Y)
	local color = if grade==2 then Color3.fromHex("FFE437") elseif grade==1 then Color3.fromHex("64FF66") else Color3.fromHex("FF625E")
	stamp(parent,pos,text,color,if grade==2 then 46 else 35,nil,if grade>0 then grade else nil,
		if circle.index%2==1 then -1 else 1,.66,58,60)
end

function Fx.block(parent,text,color,perfect)
	local size = parent.AbsoluteSize
	stamp(parent,Vector2.new(size.X*.80,size.Y*.80),text,color,if perfect then 36 else 29,nil,
		if perfect then 2 else nil,-1,.88,60,42)
end

function Fx.health(frame,fill)
	local trail = fill:Clone()
	trail.Name,trail.BackgroundColor3,trail.ZIndex = "RecentDamage",Color3.fromRGB(255,180,76),fill.ZIndex-1
	trail:ClearAllChildren()
	Instance.new("UICorner",trail).CornerRadius=UDim.new(1,0)
	trail.Parent = frame
	local last,flight
	return function(n)
		if last == n then return end
		if flight then flight:Cancel() end
		if last and n<last then
			flight=tween(trail,.31,{Size=UDim2.fromScale(n,1)},Enum.EasingStyle.Quint,.105)
		else
			trail.Size=UDim2.fromScale(n,1)
		end
		last=n
	end
end
return Fx
