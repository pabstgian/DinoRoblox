--!strict
-- The stage lives for a whole opening. Comets and bursts belong to one egg.
local Gui = require(script.Parent:WaitForChild("Gui") :: ModuleScript)
local Fx = require(script.Parent:WaitForChild("Fx") :: ModuleScript)
local HatchLight = {}
local rgb = Color3.fromHex
local white = Color3.new(1, 1, 1)
local radial = "rbxassetid://123953802071786"
local mid = Vector2.new(.5,.5)
local scale = UDim2.fromScale
local tau = 2 * math.pi
local rng = Random.new()
-- Rim, bloom, hot core. Keep dark blue in the shadows for all seven skies.
local colours = {
	{rgb("254FA1"), rgb("56CFFF"), rgb("E7FFFF")},
	{rgb("03635D"), rgb("20F590"), rgb("E2FF8D")},
	{rgb("2925B2"), rgb("218FFF"), rgb("5FFFFF")},
	{rgb("531190"), rgb("AA42FF"), rgb("FF9AFE")},
	{rgb("B23221"), rgb("FF9211"), rgb("FFF477")},
	{rgb("840956"), rgb("FF1251"), rgb("FFA368")},
	{rgb("4D25BE"), rgb("FF67FC"), rgb("69FFFF")},
}

local function palette(ctx: any): {Color3}
	return colours[math.clamp(tonumber(ctx.card.rarityOrder) or 1,1,#colours)]
end

function HatchLight.tint(ctx: any): Color3
	local p = palette(ctx)
	return p[2]:Lerp(p[3], .42)
end

local function haze(parent: Instance, name: string, c: Color3, x: number, y: number, w: number, h: number, alpha: number, z: number): ImageLabel
	return Gui.new("ImageLabel", {
		Name = name, AnchorPoint = mid, Position = scale(x,y), Size = scale(w,h),
		Image = radial, ImageColor3 = c, ImageTransparency = alpha,
		BackgroundTransparency = 1, ZIndex = z, Parent = parent,
	})
end

local function layer(parent: Instance, name: string, z: number): Frame
	return Gui.new("Frame", {
		Name = name, AnchorPoint = mid, Position = scale(.5,.5), Size = scale(1,1),
		BackgroundTransparency = 1, ZIndex = z, Parent = parent,
	})
end

-- Four-point stars built with feathered light, with a sharp core at small sizes.
local function star(parent: Instance, c: Color3, s: number): Frame
	local f = layer(parent,"Star",4)
	f.Size = scale(s,s)
	haze(f,"Bloom",c,.5,.5,1.7,1.7,.28,1)
	haze(f,"Spire",white,.5,.5,.17,1,0,2)
	haze(f,"Cross",white,.5,.5,.82,.16,0,2)
	local tip = layer(f,"Facet",3)
	tip.BackgroundTransparency = 0
	tip.BackgroundColor3 = white
	tip.BorderSizePixel = 0
	tip.Rotation = 45
	tip.Size = scale(.16,.16)
	return f
end

-- Sibling Z ordering keeps the entire sky behind the existing scripted effects.
function HatchLight.prepare(back: Frame, egg: Color3?)
	if back:FindFirstChild("HatchSky") then return end
	local sky = layer(back,"HatchSky",0)
	sky.Size = scale(1.09,1.09)
	sky.BackgroundColor3 = rgb("161349")
	sky.BackgroundTransparency = 0
	sky.BorderSizePixel = 0
	Gui.gradient(sky,ColorSequence.new({
		ColorSequenceKeypoint.new(0,rgb("7168B1")),
		ColorSequenceKeypoint.new(.55,white),
		ColorSequenceKeypoint.new(1,rgb("55488A")),
	}),90)
	local accent = if egg then Color3.fromHSV(select(1,egg:ToHSV()),.72,1) else rgb("FFC762")
	haze(sky,"Cloud",rgb("2158DA"),.5,.47,1.36,1.57,.04,1)
	haze(sky,"Dawn",rgb("396CFF"),.5,.78,1.6,.48,.37,1)
	local ring = layer(sky,"Corona",2)
	ring.Position = scale(.5,.47)
	ring.Size = scale(1.5,1.5)
	Gui.new("UIAspectRatioConstraint",{AspectRatio=1, DominantAxis=Enum.DominantAxis.Height, Parent=ring})
	local rays = layer(ring,"Rays",1)
	local fade = NumberSequence.new({
		NumberSequenceKeypoint.new(0,1), NumberSequenceKeypoint.new(.31,.89),
		NumberSequenceKeypoint.new(.5,.76), NumberSequenceKeypoint.new(.69,.89),
		NumberSequenceKeypoint.new(1,1),
	})
	for i = 1, 14 do
		local ray = layer(rays,"Ray",1)
		ray.Rotation = (i + rng:NextNumber(-.21,.21)) * 180 / 14
		ray.Size = scale(rng:NextNumber(.78,1.36), if i%3 == 0 then .007 else rng:NextNumber(.024,.071))
		ray.BorderSizePixel = 0
		ray.BackgroundTransparency = .22
		ray.BackgroundColor3 = rgb("B4F8FF")
		Gui.gradient(ray,nil,0,fade)
	end
	haze(ring,"Bloom",rgb("4CE8FF"),.5,.5,.84,.84,.08,2)
	haze(ring,"Heart",accent,.5,.5,.5,.5,.04,3)
	haze(ring,"Centre",white,.5,.5,.32,.32,.11,3)
	local stars = {}
	for i = 1, 44 do
		local s = rng:NextNumber(.017,.068)
		local f = star(ring,if i%3 == 0 then accent else rgb("94EFFF"),s)
		table.insert(stars,{node=f, u=rng:NextNumber(), v=rng:NextNumber(), size=s, pace=rng:NextNumber(.013,.038)})
	end
	local t = 0
	Fx.addUpdater(function(_,dt)
		if not sky.Parent then return false end
		t += dt
		rays.Rotation = (t*5)%360
		for _,a in stars do
			local f = a.node
			local size = a.size * (.54+.46*math.sin(t*3+a.u*90))
			f.Size = scale(size,size)
			f.Position = scale(1.38*a.u-.19+.011*math.sin(t+a.v*50), .87-((a.v+t*a.pace)%.7))
		end
		return true
	end)
end

function HatchLight.reveal(ctx: any)
	local sky = ctx.fxBack:FindFirstChild("HatchSky")
	if not sky or not ctx.spotlight then return end
	local p = palette(ctx)
	local ring = sky.Corona
	local duration = .29 * ctx.speed
	Gui.tween(sky,duration,{BackgroundColor3=p[1]:Lerp(rgb("070525"),.53)})
	Gui.tween(sky.Cloud,duration,{ImageColor3=p[1]})
	Gui.tween(sky.Dawn,duration,{ImageColor3=p[2]})
	Gui.tween(ring.Bloom,duration,{ImageColor3=p[2]})
	Gui.tween(ring.Heart,duration,{ImageColor3=p[3]})
	for i,ray in ring.Rays:GetChildren() do
		local tint = if ctx.card.rarity == "Secret" then Color3.fromHSV(i/14,.62,1) else p[3]
		Gui.tween(ray,duration,{BackgroundColor3=tint,BackgroundTransparency=0})
	end
	ring.Size = scale(1.05,1.05)
	Gui.tween(ring,.65*ctx.speed,{Size=scale(1.85,1.85)},Enum.EasingStyle.Quint)
end

-- Switch between the planes in front of and behind the 3D shell on each half turn.
function HatchLight.charge(ctx: any)
	local back = ctx.maid:give(layer(ctx.holderBack,"Charge",3))
	local front = ctx.maid:give(layer(ctx.holderFront,"Charge",3))
	local count = if ctx.spotlight then 17 else 5
	local tails = {}
	local warm = if ctx.eggColor then ctx.eggColor:Lerp(rgb("FFDB74"),.76) else rgb("FFDB74")
	for j,c in {warm,rgb("77F9FF")} do
		local tail = {}
		for i = 1,count do
			local a = i/count
			local bead = haze(back,"Trail",white:Lerp(c,math.min(1,a*3)),.5,.5,.06,.06,a*.64,2)
			table.insert(tail,bead)
		end
		tails[j] = {beads=tail, head=star(back,c,.15)}
	end
	local angle = 0
	Fx.addUpdater(function(dt)
		if not back.Parent or ctx.hatched or ctx.finalized then
			back:Destroy()
			front:Destroy()
			return false
		end
		local energy = math.clamp(ctx.energy or 0,0,1)
		angle += dt*(3.4+energy*6)/math.max(.42,ctx.speed)
		for j,tail in tails do
			for i,bead in tail.beads do
				local a = angle+(j-1)*math.pi-(i-1)*.095
				local r = .405-.16*energy^5
				local side, depth = math.cos(a),math.sin(a)
				local pos = scale(.5+side*r,.64-.26*energy+.09*depth+.12*side*math.cos(angle*.36))
				local plane = if depth>0 then front else back
				if bead.Parent ~= plane then bead.Parent = plane end
				local s = (.073+.022*depth)*(1-.78*(i-1)/count)
				bead.Position = pos
				bead.Size = scale(s,s)
				if i==1 then
					tail.head.Position = pos
					tail.head.Rotation = a*24
					if tail.head.Parent ~= plane then tail.head.Parent = plane end
				end
			end
		end
		return true
	end)
end

function HatchLight.burst(ctx: any)
	ctx.hatched = true
	local p = palette(ctx)
	local flash = ctx.maid:give(haze(ctx.holderFront,"Flare",p[3]:Lerp(white,.7),.5,.5,.42,.42,0,4))
	ctx.tween(flash,.43,{ImageTransparency=1,Size=scale(1.9,1.9)})
	local sparks = ctx.maid:give(layer(ctx.holderFront,"Supernova",3))
	local count = if ctx.spotlight then 14 else 6
	for i = 1,count do
		local a = tau*(i+rng:NextNumber(-.3,.3))/count
		local r = if ctx.spotlight then rng:NextNumber(.58,.95) else rng:NextNumber(.35,.54)
		local f = star(sparks,if i%2 == 0 then p[3] else p[2],rng:NextNumber(.09,.23))
		f.Position = scale(.5+.15*math.cos(a),.5+.15*math.sin(a))
		ctx.tween(f,rng:NextNumber(.53,.92),{Position=scale(.5+r*math.cos(a),.5+.78*r*math.sin(a)),
			Rotation=rng:NextNumber(-95,95),Size=scale(0,0)},Enum.EasingStyle.Quad)
	end
end

function HatchLight.aura(ctx: any)
	local p = palette(ctx)
	local back = ctx.holderBack
	if not ctx.spotlight then
		haze(back,"Halo",p[2],.5,.55,1.33,1.32,.12,1)
		haze(back,"Core",p[3],.5,.55,.96,.81,.23,2)
	end
	haze(back,"Footlight",p[3],.5,.811,.92,.128,.18,3)
	haze(back,"Contact",rgb("201439"),.5,.81,.55,.067,.42,4)
end

return HatchLight
