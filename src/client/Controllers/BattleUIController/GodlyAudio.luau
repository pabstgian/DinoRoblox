--!nonstrict
-- Local cinematic mix. All cue windows use the same clock as the camera.
local SoundController=require(script.Parent.Parent.SoundController)
local sounds=require(game:GetService("ReplicatedStorage").Shared.Config.Sounds).list

-- Free Creator Store Foley and ambiences, plus the game's existing samples.
local samples={
	stoneA="rbxassetid://140594308250996", -- YuvoNet, Stone Footstep 5
	stoneB="rbxassetid://133325104274958", -- Stone Footstep 1
	stoneC="rbxassetid://85682518019906", -- Stone Footstep 3
	chain="rbxassetid://9114792335", -- Pro Sound Effects, Heavy Chain 5
	wing="rbxassetid://9120770224", -- Pro Sound Effects, Wing Flaps 3
	air="rbxassetid://1839200575", -- APM, Earth Wind Soft OL
	drone="rbxassetid://1837835400", -- APM, Windy Dark Place
	bell="rbxassetid://1835336539", -- APM, Death Toll Church Bell
	boom="rbxassetid://1837830597", -- APM, Synthetic Boom 09
	swell="rbxassetid://1841354575", -- APM, Deep Gaia Soft Breath Impact
	roll="rbxassetid://1841354569", -- APM, Deep Gaia Rolling Impact 4
	gust="rbxassetid://94321371111141", -- MSDLF, WX Wind Gust 02
	cinders="rbxassetid://134868242817030", -- Osmel8311, Fire CampfireLoop2
}

local function score(angel)
	local cues={}
	local function cue(at,key,level,speed,length,fade,attack,offset)
		table.insert(cues,{at=at,key=key,level=level,speed=speed,length=length,
			fade=fade,attack=attack or .009,offset=offset or 0})
	end
	-- Last stand. Leave room after the heartbeat before the transformation.
	cue(0,"lowHp",.13,1,3.92,.84,.11)
	cue(.35,"mythicRumble",.47,.84,4.92,1.1,1.6)
	cue(4.36,"swell",.23,.88,1.26,.35,.24)
	cue(5.64,"boom",.48,.94,3.22,1.15)
	if angel then
		cue(5.73,"wing",.22,.66,1.43,.52,.02,.14)
		cue(6.08,"comboAppear",.14,.5,2.66,.97)
		cue(6.69,"comboAppear",.09,.75,2.53,.97)
		cue(7.54,"wing",.18,.81,1.12,.49,.02,.14)
		cue(8.94,"swell",.24,.94,1.13,.23,.14)
		cue(10.11,"battleStart",.6,.84,2.02,.84)
	else
		cue(5.78,"drone",.23,.87,6.28,1.27,.43)
		cue(6.29,"legendaryRoar",.86,.74,2.99,.84)
		cue(8.73,"epicThunder",.26,.86,3.21,1.24,.45)
		cue(10.06,"dinoPetrify",.4,.82,1.82,.65,.03,.34)
	end
	cue(10.09,"eggImpact",.44,.8,1.95,.81)
	-- Both attacks resolve to still air before the first foot lands.
	cue(12.22,"air",.088,.91,7.41,1.3,.65)
	local steps={12.71,13.26,13.75,14.19,14.58,14.95,15.31,15.65,16.01,16.38,16.77,17.21,17.7,18.25}
	local stones={"stoneA","stoneB","stoneC","stoneB","stoneA","stoneC"}
	local levels={stoneA=.34,stoneB=.31,stoneC=.57}
	for i,at in steps do
		-- Half strides of the eased 14-step walk in GodlyVerdict.
		local key=stones[(i-1)%#stones+1]
		local gain=if i==1 then .64 elseif i==#steps then 1.16 else 1
		cue(at-.065,key,levels[key]*gain,.88+.037*(i%4),.37,.11,.008,.02)
	end
	if angel then
		for _,at in {12.73,14.58,16.03,17.68} do
			cue(at,"chain",.71,.89,1.13,.38,.04,.14)
		end
		cue(18.39,"bell",.46,.87,2.78,1.04,.024,.13)
		cue(18.91,"comboAppear",.084,.5,1.49,.51)
		cue(19.32,"comboAppear",.069,.625,1.12,.34)
		cue(19.71,"comboAppear",.072,.75,.82,.26)
		cue(20.23,"specialWindup",.25,.69,.76,.28,.01,.31)
		cue(20.56,"boom",.37,1.15,.89,.29)
	else
		-- A little low-end movement under the last steps, then the hands rise.
		cue(16.72,"mythicRumble",.53,.79,3.74,.65,1.48)
		cue(18.42,"dinoPetrify",.56,.78,1.93,.46,.01,.36)
		cue(18.53,"roll",.3,.81,2.5,.79,.18,.35)
		cue(19.92,"wing",.22,.64,.96,.4,.019,.15)
		cue(20.67,"eggImpact",.36,.95,.72,.23)
	end
	-- Floor fracture, accelerating air, then a short break before landing.
	cue(21.46,"fossilize",.18,1.08,1.26,.58,.014,.3)
	cue(21.49,"boom",.42,.82,2.62,1.26)
	cue(21.73,"gust",1.78,.91,4.02,.59,.47,.88)
	cue(22.95,"air",.17,1.14,2.79,.54,1.6)
	cue(23.3,"mythicRumble",.75,1,2.42,.52,.74)
	cue(25.91,"eggImpact",.52,1.03,1.04,.39)
	cue(25.94,"boom",.38,.74,1.04,.47)
	cue(26.03,"cinders",.23,1,.94,.39,.11)
	return cues
end

local function wire(source,target)
	local w=Instance.new("Wire")
	w.SourceInstance=source
	w.TargetInstance=target
	w.Parent=source
end

local function smooth(x)
	x=math.clamp(x,0,1)
	return x*x*(3-2*x)
end

return function(parent,angel,duration)
	local root=Instance.new("Folder",parent)
	root.Name="GodlyAudio"
	local eq=Instance.new("AudioEqualizer",root)
	eq.HighGain=-6
	eq.MidGain=-1
	local room=Instance.new("AudioReverb",root)
	room.DecayTime=1.25
	room.WetLevel=-16
	local compressor=Instance.new("AudioCompressor",root)
	compressor.Threshold=-12
	compressor.Ratio=3
	compressor.Attack=.008
	compressor.Release=.16
	local master=Instance.new("AudioFader",root)
	master.Volume=0
	wire(eq,room)
	wire(room,compressor)
	wire(compressor,master)
	wire(master,Instance.new("AudioDeviceOutput",root))
	local cues=score(angel)
	for _,c in cues do
		-- Allocate and load on scene entry, never wait for a network fetch during a shot.
		local p=Instance.new("AudioPlayer")
		p.Name=c.key
		p.Asset=samples[c.key] or sounds[c.key].id
		p.Volume=0
		p.PlaybackSpeed=c.speed
		p.Parent=root
		wire(p,eq)
		c.player=p
	end

	local release=SoundController.beginCinematic()
	local function update(t)
		master.Volume=SoundController.getVolume("master")*SoundController.getVolume("sfx")
			*smooth((duration-t)/.26)
		for _,c in cues do
			local age=t-c.at
			local p=c.player
			if age<0 or age>=c.length then
				if c.started then
					p:Stop()
					c.started=false
				end
			elseif p.IsReady then
				if not c.started then
					c.started=true
					local pos=c.offset+age*c.speed
					if pos>=p.TimeLength then continue end
					p.TimePosition=pos
					p:Play()
				end
				p.Volume=c.level*smooth(age/c.attack)*smooth((c.length-age)/c.fade)
			end
		end
	end
	local function stop()
		release()
		root:Destroy()
	end
	return update,stop
end
