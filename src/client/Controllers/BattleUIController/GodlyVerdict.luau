--!nonstrict
local Realms=require(script.Parent.GodlyRealms)
local Bindings=require(script.Parent.GodlyBindings)
local Trainer=require(script.Parent.GodlyTrainer)
local Sun=require(script.Parent.AureonFx)
local V,C,A,RGB=Vector3.new,CFrame.new,CFrame.Angles,Color3.fromRGB
local X,Y,Z=Vector3.xAxis,Vector3.yAxis,Vector3.zAxis
local pi,sin,cos=math.pi,math.sin,math.cos
local warm,gold,bright=RGB(255,224,166),RGB(255,169,26),RGB(255,252,236)
local flame,red=RGB(255,132,24),RGB(255,29,7)
local function sat(t) return math.clamp(t,0,1) end
local function rise(t,a,b)
	local k=sat((t-a)/(b-a))
	return k*k*(3-2*k)
end
local function lamp(f,color,range)
	local at=Instance.new("Attachment",f.anchor)
	local l=Instance.new("PointLight",at)
	l.Color=color
	l.Range=range
	l.Brightness=0
	return function(p,b) at.Position=p l.Brightness=b end
end

return function(s)
	local set=Realms.make(s)
	local angel=s.angel
	local f=set.fx
	local move=Trainer.make(s,s.arena,s.target.ref,true)
	local props=if angel then Bindings.chains(set) else Bindings.arms(set)
	local camera=s.camera
	local key=lamp(f,warm,22)
	local rim=lamp(f,red,28)
	local judge=lamp(f,warm,38)
	local cloud=lamp(f,RGB(190,217,255),58)
	local fill=lamp(f,RGB(233,242,255),39)
	local function shot(pos,focus,fov,roll,power,t)
		local ratio=math.max(1,1.46*camera.ViewportSize.Y/math.max(camera.ViewportSize.X,1))
		local jitter=V(math.noise(t*36,7),math.noise(9,t*39),0)*power
		camera.FieldOfView=math.min(91,math.deg(2*math.atan(math.tan(math.rad(fov*.5))*ratio)))
		camera.CFrame=CFrame.lookAt(set.origin+pos+jitter,set.origin+focus)*A(0,0,roll)
		camera.Focus=C(set.origin+focus)
	end
	return function(t)
		local h=set.h
		local u=sat((t-12.42)/6.12)
		local dist=14*(u-sin(u*pi*2)*.04)
		local stride=rise(t,12.38,12.87)*(1-rise(t,18.04,18.59))
		local phase=dist*pi
		local alarm=rise(t,19.27,20.73)
		local up=rise(t,18.25,19.85)
		local grab=rise(t,19.9,20.97)
		local drop=math.max(0,t-21.51)
		local fall=sat(drop/4.47)
		local below=rise(drop,1.3,2.2)
		local slam=rise(t,25.9,26.08)
		local float=if angel then .89*alarm else 2.73*grab
		local y=(if angel then 0 else dist*.72)+.136*math.abs(sin(phase))*stride+float
		y-=(h+float+115.26)*fall^1.78
		local path=V(.103*sin(phase)*stride,y,14-1.46*dist)
		local tumble=rise(drop,.2,1.4)
		local turn=if angel then .79*sin(drop*3.15) else .38*sin(drop*3.1)
		local tilt=if angel then -.66*sin(drop*4) else -.25*sin(drop*5)
		local land=rise(t,25.83,26.15)
		local victim=C(set.origin+path)*A(tilt,turn,.35*sin(4*drop)):Lerp(A(0,-.23,0),land)
		local head,wrists,body
		if move then
			head,wrists,body=move(t,0,0,false,{frame=victim,phase=phase,stride=stride,alarm=alarm*(1-tumble*.74),
				fall=tumble*(1-land),land=land,look=rise(t,15.86,18.62)})
			head-=set.origin
			body-=set.origin
		else
			body=path+Y*2.85
			head=path+Y*4.72
		end
		f:begin()
		Realms.update(set,t,drop,below,body)
		local dark=sat((2.23-game.Lighting.Brightness)*1.52)
		judge(V(2,21,-10),.23+.29*dark)
		cloud(V(0,21,9),.045+.45*dark)
		key(body+V(1,4,6),.073+.17*below+dark*.07)
		fill(body+V(0,2,-9),.12+.12*dark+.47*below)
		rim(body+V(-4,-1,-5),alarm*(.14+.43*below))
		local crack=rise(t,20.45,21.54)*(1-rise(t,21.7,22.31))
		local point=V(0,h+.24,-6.44)
		if angel then
			if wrists then props(wrists,t,drop,land) end
			local glow=rise(t,18.78,20.26)*(1-rise(t,21.37,21.58))
			local face=set.hammer
			local muzzle,axis=face.Position,face.RightVector
			local a,b=face.UpVector,face.ZVector
			local fire=rise(t,20.27,20.61)
			local energy=glow*fire
			local tip=muzzle:Lerp(set.aim,fire)
			Sun.seal(f,muzzle+axis*.39,a,b,2.57*glow,t*1.8,glow,false)
			f:star(muzzle,face.ZVector,1.7*glow,bright,glow)
			if energy>.01 then
				local pulse=.95+.095*sin(39*t)
				f:ray(muzzle,tip,1.52*pulse,1.92,gold,.32*energy)
				f:ray(muzzle,tip,.69*pulse,1.16,gold,energy)
				f:ray(muzzle,tip,.33*pulse,.62,bright,energy)
				for i=1,3 do
					local u=((t-20.27)*1.88+i/3)%1
					local r=.58+u*.74
					f:ring(muzzle:Lerp(tip,u),a,b,r,.083,bright,sin(u*pi)*energy)
				end
				f:star(tip,X,2.2*energy,bright,energy)
				f:burst(set.aim,sat((t-20.57)/.77),6,gold,bright,18)
			end
			Sun.seal(f,point,X,Z,6.2*fire,t*3,crack,false)
			f:burst(point,sat((t-21.27)/.9),13,gold,bright,24)
		else
			if t>18 then
				local release=rise(t,24.57,25.53)
				props(body-Y*release*22,up,grab*(1-release),tumble,t)
			end
			for _,d in {-1,1} do
				local pit=point+X*d*8
				local alpha=up*(1-rise(t,21.59,22.22))
				f:ring(pit,X,Z,5*up,.38,red,alpha)
				f:ring(pit+Y*.19,X,Z,4*up,.18,flame,alpha)
				f:burst(pit,sat((t-18.51)/1.52),14,red,flame,16)
			end
		end
		if drop>0 then
			local opening=rise(drop,0,.45)
			f:ring(point,X,Z,6*opening,.61,red,1-below)
			f:ring(point,X,Z,5.43*opening,.22,flame,1-below)
			local impact=sat((t-25.94)/.96)
			local center=V(0,-115.13,-6.44)
			f:burst(center,impact,17,flame,red,40)
			if impact>0 then
				f:ring(center,X,Z,impact*20,.43,flame,1-impact)
			end
		end
		f:finish()
		s.grade.Brightness=-.077+.079*dark-.034*below
		s.grade.TintColor=RGB(172,205,253):Lerp(RGB(255,215,198),below)
		s.grade.Saturation=-.15+.19*below
		s.grade.Contrast=-.052+.087*below
		s.bloom.Intensity=.035+.042*crack+.07*slam
		local shake=.017+.13*crack+.3*slam*(1-rise(t,26.05,26.7))
		if t<14.97 then
			local k=rise(t,12.36,15.02)
			shot(path+V(16-11*k,10-3*k,21-7*k),path+V(0,8.1+.96*k,-8.3),54,-.043+.061*k,shake,t)
		elseif t<16.86 then
			local k=(t-14.97)/1.89
			shot(path+V(3.24-2.18*k,(angel and 4.14 or 5.76)+.5*k,-7.82),body+Y*.36,49,-.085+.094*k,shake,t)
		elseif t<18.55 then
			local k=(t-16.86)/1.69
			shot(path+V(-3.4+3*k,2.55+2*k,9.5),V(0,h+10.4,-20),65,.055-.062*k,shake,t)
		elseif t<20.22 and angel then
			local k=(t-18.55)/1.67
			shot(V(8-3*k,11-3*k,4-2*k),V(-5,16.25,-13.8),55,-.058+.08*k,shake,t)
		elseif t<20.12 and not angel then
			local k=(t-18.55)/1.57
			shot(body+V(-3+6*k,4.4-1.9*k,-12),body+Y,66,.06-.124*k,shake+up*.1,t)
		elseif t<21.67 then
			local k=rise(t,20.12,21.67)
			if angel then
				shot(point+V(9-8*k,9+4*k,20-3*k),point+V(-4.1,10.4-k,-4.7),65,-.056+.09*k,shake,t)
			else
				shot(body+V(3-4*k,4.1-2.77*k,-12+3*k),body,63,-.1+.17*k,shake,t)
			end
		elseif drop<2.41 then
			local k=drop/2.41
			shot(body+V(1.6,14,2+2*k),body,64,k*.62,shake,t)
		elseif t<25.83 then
			local k=rise(t,23.92,25.83)
			local a=-.63+.75*k
			local d=if angel then 10+6*k else 12+4*k
			shot(body+V(d*sin(a),1-3*k,-d*cos(a)),body+Y*(1.25*k),55,.14-.21*k,.08,t)
		else
			local k=rise(t,25.83,27)
			shot(V(2.2-3*k,-111.7-2*k,-19-4*k),V(0,-111.9+4*k,-6.44),57,.047-.062*k,shake,t)
		end
	end
end
