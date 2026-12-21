--!strict
-- One set of positional voices per live ring. Both broadcasts hear that ring.
-- SoundController preloads these clips and owns the master, SFX and cinematic
-- mix. Keep exhibition cues out of its gameplay cooldowns and active count.
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Sounds = require(game:GetService("ReplicatedStorage").Shared.Config.Sounds)

local Audio = {}
local player = Players.LocalPlayer

type Cue = { key: string, gain: number, pitch: number, hold: number }
local cues: { [string]: Cue } = {
	Roar = { key = "dinoEnter", gain = 0.46, pitch = 1, hold = 1.15 },
	Windup = { key = "specialWindup", gain = 0.32, pitch = 0.88, hold = 0.27 },
	Hit = { key = "hit", gain = 0.64, pitch = 0.87, hold = 0.38 },
	Heavy = { key = "hitSpecial", gain = 0.49, pitch = 0.94, hold = 0.64 },
	KO = { key = "ko", gain = 0.56, pitch = 0.92, hold = 1.02 },
	Victory = { key = "dinoEnter", gain = 0.61, pitch = 0.93, hold = 1.82 },
}
-- The opening calls overlap as each fighter answers the other.
cues.Reply = cues.Roar

-- A stable timbre per species, independent of the fight's random sequence.
local function timbre(id: string): number
	local hash = 0
	for i = 1, #id do
		hash = (hash * 31 + string.byte(id, i)) % 23
	end
	return 0.86 + hash * 0.01
end

local function muted(): boolean
	return player:GetAttribute("InBattle") == true or SoundService:GetAttribute("DrawSecretSilence") == true
end

function Audio.new(parent: Instance, center: Vector3)
	local anchor = Instance.new("Part")
	anchor.Name = "ArenaAudio"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one
	anchor.Position = center
	anchor.Parent = parent

	local voices: { [string]: { point: Attachment, sound: Sound, fade: Tween } } = {}
	for name, cue in cues do
		local asset = Sounds.assetId(cue.key)
		if asset == "" then
			continue
		end
		local point = Instance.new("Attachment")
		point.Name = name
		point.Parent = anchor
		local sound = Instance.new("Sound")
		sound.Name = cue.key
		sound.SoundId = asset
		sound.RollOffMode = Enum.RollOffMode.Linear
		sound.RollOffMinDistance = 108
		sound.RollOffMaxDistance = 222
		sound.Parent = point
		local envelope = TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, cue.hold)
		local fade = TweenService:Create(sound, envelope, { Volume = 0 })
		voices[name] = { point = point, sound = sound, fade = fade }
	end

	local function stopIfMuted()
		if muted() then
			for _, voice in voices do
				voice.sound:Stop()
			end
		end
	end
	local battle = player:GetAttributeChangedSignal("InBattle"):Connect(stopIfMuted)
	local silence = SoundService:GetAttributeChangedSignal("DrawSecretSilence"):Connect(stopIfMuted)

	local audio = {}
	function audio:cue(name: string, id: string, pos: Vector3, index: number?)
		if name == "Roar" and pos.X > center.X then
			name = "Reply"
		end
		local voice = voices[name]
		if not voice or muted() or not anchor.Parent then
			return
		end
		local group = SoundService:FindFirstChild("GameSfxGroup")
		local sound = voice.sound
		-- Skip a cold clip instead of playing an impact after the hit.
		if not group or not group:IsA("SoundGroup") or group.Volume == 0 or not sound.IsLoaded then
			return
		end
		local cue = cues[name]
		local entry = Sounds.get(cue.key)
		voice.fade:Cancel()
		sound:Stop()
		voice.point.Position = pos - center
		sound.SoundGroup = group
		sound.Volume = cue.gain * (if entry then entry.volume or 1 else 1)
		local inflection = if index then 0.96 + (index * 3 % 5) * 0.02 else 1
		sound.PlaybackSpeed = cue.pitch * timbre(id) * inflection
		sound:Play()
		voice.fade:Play()
	end

	function audio:destroy()
		battle:Disconnect()
		silence:Disconnect()
		for _, voice in voices do
			voice.fade:Cancel()
		end
		table.clear(voices)
		anchor:Destroy()
	end
	return audio
end

return Audio
