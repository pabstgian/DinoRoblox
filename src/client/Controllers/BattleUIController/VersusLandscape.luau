--!strict
-- Kleine Bühnenkulisse im Stil von MapLook.Land. Keine Kopie der Welt oder ihrer Skripte.
local Kit = require(script.Parent.Parent.Parent.UIStyle.Kit) :: any
local TweenService = game:GetService("TweenService")
local hex = Color3.fromHex
local white = hex("FFFFFF")
local center = Vector2.new(.5,.5)
local palettes = {
	-- Himmel, Horizont, Ferne, Felsen, Schatten, Licht, Boden
	Trias   = {"A34562","FFD990","E68B59","AD4735","56263A","FFF3A3","DE8143"},
	Jura    = {"147AB4","FFF6B0","67BAB0","237969","103F47","EDFF94","79BC50"},
	Kreide  = {"401F52","FF9254","B44542","5F2E42","271932","FFC247","763143"},
	Eiszeit = {"394CA8","B3FFF5","8CCAE7","5290CC","183675","EFFFFF","AADFF5"},
}

local function scenery(parent: Instance, age: string, p: {Color3})
	local view: ViewportFrame = Kit.new("ViewportFrame", {
		Name="Horizon", Size=UDim2.fromScale(1,1), ZIndex=2,
		Ambient=hex("E7EEFF"), LightColor=hex("64492E"), LightDirection=Vector3.new(-1,-1,-.3),
	}, parent)
	local camera = Instance.new("Camera")
	camera.FieldOfView = 28
	camera.CFrame = CFrame.new(0,0,50/math.tan(math.rad(14)))
	camera.Parent = view
	view.CurrentCamera = camera

	-- Bildkoordinaten in Prozent, positive Tiefe nach vorne. Alle Schichten teilen eine Kamera.
	local function draw()
		local size = view.AbsoluteSize
		if size.Y < 1 then return end
		local ratio = size.X / size.Y
		local last = view:FindFirstChild("Ridge")
		if last then last:Destroy() end
		local ridge = Instance.new("Folder")
		ridge.Name = "Ridge"
		local rng = Random.new(604)
		local function block(x:number,y:number,z:number,w:number,h:number,color:Color3,angle:number?,yaw:number?)
			local part = Instance.new("Part")
			part.Anchored = true
			part.CastShadow = false
			part.Material = Enum.Material.SmoothPlastic
			part.Color = color
			part.Size = Vector3.new(w,h,math.min(w,3))
			part.CFrame = CFrame.new((x-50)*ratio,50-y,z)
				* CFrame.Angles(0,0,math.rad(angle or 0)) * CFrame.Angles(0,math.rad(yaw or 0),0)
			part.Parent = ridge
		end
		for i=0,16 do
			local x = i*6.25
			local y = rng:NextNumber(35,49)
			block(x,y+14,-12,29,29,p[3],45)
			if age == "Eiszeit" then block(x,y-1,-10,10,10,p[6],45) end
		end
		for _,dir in {-1,1} do
			local function at(x:number):number return 50+dir*(50-x) end
			if age == "Trias" then
				for i=0,5 do
					local x = at(i*7)
					local y = ({17,27,35,44,33,41})[i+1]
					local w = ratio*rng:NextNumber(6,10)
					block(x,y+20,-6,w,40,p[4],0,20*dir)
					block(x,y,-3,w*1.1,2,p[3])
					block(x,y+7,-3,w,2,p[5])
					block(x,y+12,-3,w,.8,p[3])
				end
			elseif age == "Kreide" then
				local peak = at(if dir==1 then 16 else 29)
				block(peak,53,-5,47,47,p[4],45)
				block(peak,24,-2,10,3,hex("FF541D"))
				for i=0,4 do
					block(peak+i*1.9*dir/ratio,25+i*3,0,1.4,5,p[6],(if i%2==0 then 48 else 6)*dir)
					block(peak-i*2*dir/ratio,25+i*2.1,0,1,4,hex("FF5921"),-45*dir)
					for j=-1,1 do
						block(peak+(i*i*.51+j*(1+i))/ratio,20-i*3+j,-6+j,4+i*1.7,3+i,
							p[4]:Lerp(p[1],.4+i*.1),25*j)
					end
				end
			end
			for i=0,11 do
				local x=at(i*4.4)
				block(x,rng:NextNumber(49,58),1,17,24,p[4],rng:NextNumber(-40,40),30)
			end
			for i=0,5 do
				local x=at(({2,7,12,33,39,44})[i+1])
				local h=({42,31,19,15,22,18})[i+1]
				local color=if i<2 then p[5] else p[4]:Lerp(p[5],.55)
				if age=="Jura" then
					block(x,55-h/2,4,1.8,h,color,dir*7)
					local crown = x + dir*h*.06/ratio
					for _,side in {-1,1} do
						for j=0,2 do
							local length = h*(.35-j*.05)
							local angle = math.rad(38-j*45)
							local dx = math.cos(angle)*length*side
							local dy = -math.sin(angle)*length
							block(crown+dx*.47/ratio,55-h+dy*.47,7,length,h*.065,color,side*(38-j*45))
							block(crown+dx*.95/ratio,55-h+dy*.9+h*.04,8,length*.45,h*.048,color,side*(8-j*42))
						end
					end
				elseif age=="Eiszeit" then
					for j=0,2 do
						local w=h*(.23+j*.04)
						block(x,58-h*.84+j*h*.22,4+j*2,w,w,color,45)
						block(x,56-h*.84+j*h*.22,5+j*2,w*.76,w*.76,p[7],45)
					end
				else
					block(x,62-h*.38,5,h*.24,h*.76,color,dir*9,25)
				end
			end
		end
		ridge.Parent = view
	end
	view:GetPropertyChangedSignal("AbsoluteSize"):Connect(draw)
	draw()
end

return function(parent: Instance, age: string)
	local p: {Color3} = {}
	for _,code in (palettes :: any)[age] or palettes.Trias do table.insert(p,hex(code)) end
	local sky = Kit.new("Frame",{Name="Biome",Size=UDim2.fromScale(1,1),ZIndex=1,
		BackgroundColor3=white,gradient={top=p[1],bottom=p[2]}},parent)
	local function wash(y:number,h:number,top:Color3,bottom:Color3,z:number)
		return Kit.new("Frame",{Position=UDim2.fromScale(0,y),Size=UDim2.fromScale(1,h),
			BackgroundColor3=white,gradient={top=top,bottom=bottom},ZIndex=z},sky)
	end
	wash(0,.54,p[1],p[2],1)
	for i=3,0,-1 do
		local sun = Kit.new("Frame",{Name="Sun",AnchorPoint=center,Position=UDim2.fromScale(.21,.26),
			Size=UDim2.fromScale(1,.16+i*.065),BackgroundColor3=p[6],BackgroundTransparency=if i==0 then .04 else .89,
			ZIndex=1,corner=999},sky)
		Kit.new("UIAspectRatioConstraint",{AspectRatio=1},sun)
	end
	for i=1,10 do
		local x = ((i*37)%101)/100
		local y = .11+((i*23)%20)/100
		Kit.new("Frame",{Name="Cloud",Position=UDim2.fromScale(x,y),
			Size=UDim2.fromScale(.04+.035*(i%4),.006+.003*(i%3)),BackgroundColor3=p[2],
			BackgroundTransparency=.72,ZIndex=1},sky)
	end
	scenery(sky,age,p)
	wash(.448,.552,p[7],p[5],3)
	local rng=Random.new(85)
	for i=1,24 do
		local y=rng:NextNumber(.46,.86)
		Kit.new("Frame",{BackgroundColor3=if i%2==0 then p[5] else p[2],BackgroundTransparency=.7,
			Position=UDim2.fromScale(rng:NextNumber(0,1),y),Size=UDim2.fromScale(rng:NextNumber(.03,.23),rng:NextNumber(.002,.009)),ZIndex=4},sky)
	end
	for i=1,30 do
		local x,y=rng:NextNumber(),rng:NextNumber()
		local d=rng:NextInteger(2,6)
		local mote=Kit.new("Frame",{BackgroundColor3=p[6],BackgroundTransparency=rng:NextNumber(.1,.6),
			Position=UDim2.fromScale(x,y),Size=UDim2.fromOffset(d,d),Rotation=45,ZIndex=5},sky)
		TweenService:Create(mote,TweenInfo.new(4,Enum.EasingStyle.Linear),{
			Position=UDim2.fromScale(x+.06,y+(if age=="Eiszeit" then .25 else -.19)), BackgroundTransparency=1,
		}):Play()
	end
end
