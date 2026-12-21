--!strict
-- One spatial crowd for the physical ring, also used inside private arenas.
-- SoundController's GameSfxGroup supplies live settings and cinematic ducking.
local SoundService = game:GetService("SoundService")

local CrowdAudio = {}

-- Pro Sound Effects, Roblox Creator Store. Fight Crowd Walla 1 loops under
-- two short Wrestling Crowd surges from opposite sides of the grandstand.
local function voice(root: Part, name: string, id: string, x: number, looped: boolean): Sound
	local point = Instance.new("Attachment")
	point.Position = Vector3.new(x, 18, 0)
	point.Name = name
	point.Parent = root
	local sound = Instance.new("Sound")
	sound.Name = name
	sound.SoundId = "rbxassetid://" .. id
	sound.Looped = looped
	sound.Volume = 0
	sound.RollOffMode = Enum.RollOffMode.Linear
	sound.RollOffMinDistance = 110
	sound.RollOffMaxDistance = 215
	sound.Parent = point
	return sound
end

function CrowdAudio.new(parent: Instance, center: Vector3)
	local root = Instance.new("Part")
	root.Name = "ArenaCrowdAudio"
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.CastShadow = false
	root.Transparency = 1
	root.Size = Vector3.one
	root.Position = center
	root.Parent = parent

	local bed = voice(root, "Stands", "9112779886", 0, true)
	local cheers = {
		voice(root, "WestCheer", "9120974507", -67, false),
		voice(root, "EastCheer", "9120974708", 67, false),
	}
	local index, peak = 0, 0
	local previous, lastCheer = -math.huge, -math.huge
	local group: SoundGroup? = nil
	local audio = {}

	function audio:step(now: number, intensity: number, reaction: number, boss: boolean)
		if not root.Parent then
			return
		end
		if not group or not group.Parent then
			local mix = SoundService:FindFirstChild("GameSfxGroup")
			if not mix or not mix:IsA("SoundGroup") then
				return
			end
			group = mix
			bed.SoundGroup = mix
			for _, cheer in cheers do
				cheer.SoundGroup = mix
			end
		end

		if now < previous then
			lastCheer, peak = -math.huge, 0
		end
		local dt = math.clamp(now - previous, 0, 0.1)
		previous = now
		if SoundService:GetAttribute("DrawSecretSilence") or (group :: SoundGroup).Volume == 0 then
			if bed.IsPlaying then
				bed:Stop()
				bed.Volume = 0
			end
			for _, cheer in cheers do
				if cheer.IsPlaying then
					cheer:Stop()
				end
			end
			peak = reaction
			return
		end

		-- Keep the calls behind the strike. A short attack and slower release
		-- carry a one-frame reaction through the recovery between punches.
		local surge = reaction > 0.35 and (peak <= 0.35 or reaction > peak + 0.18)
		peak = math.max(reaction, peak * math.exp(-dt * 2.3))
		local target = 0.031 + 0.053 * intensity + 0.065 * peak
		if boss then
			target *= 1.36
		end
		if bed.IsLoaded and not bed.IsPlaying then
			bed:Play()
		end
		local rate = if target > bed.Volume then 7 else 2.1
		bed.Volume += (target - bed.Volume) * (1 - math.exp(-dt * rate))

		-- A single bank answers each big hit, alternating sides. Keep the
		-- quieter tail of the previous shout under the next one.
		if surge and now - lastCheer >= (if boss then 1.35 else 1.9) then
			index = index % #cheers + 1
			local cheer = cheers[index]
			if cheer.IsLoaded then
				lastCheer = now
				cheer:Stop()
				cheer.PlaybackSpeed = (if boss then 0.96 else 1.03) + math.sin(now * 2.7) * 0.055
				cheer.Volume = (0.055 + 0.085 * reaction) * (if boss then 1.32 else 1)
				cheer:Play()
			end
		end
		for _, cheer in cheers do
			if cheer.IsPlaying and cheer.TimePosition > 1.05 then
				cheer.Volume *= math.exp(-dt * 2.65)
			end
		end
	end

	function audio:destroy()
		root:Destroy()
	end
	return audio
end

return CrowdAudio
