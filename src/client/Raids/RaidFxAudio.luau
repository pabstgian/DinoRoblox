--!strict
-- Keep the same asset bank and master/SFX/cutscene mix as SoundController.
-- One voice per layer keeps a coordinated team strike from stacking peaks.
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Sounds = require(game:GetService("ReplicatedStorage").Shared.Config.Sounds)

local RaidFxAudio = {}
type Voice = { sound: Sound, fade: Tween?, last: number }

function RaidFxAudio.new(folder: Folder, bossId: string)
	local voices: { [string]: Voice } = {}
	local storm = bossId == "Stormhorn"
	local ice = bossId == "Frostveil"
	local santa = bossId == "SantaClausRex"
	local krampus = bossId == "KrampusDragon" -- 22.12.2026: tiefer als Santa, sonst dieselben kurzen Klänge
	local pitch = if krampus then 0.68 elseif santa then 0.8 elseif storm then 0.83 elseif ice then 0.95 else 0.73
	local element = if storm then "epicThunder" elseif ice then "eggCrack" else "mythicImpact"

	local function play(key: string, gain: number, speed: number, hold: number)
		local group = SoundService:FindFirstChild("GameSfxGroup")
		if not group or not group:IsA("SoundGroup") or group.Volume <= 0 or SoundService:GetAttribute("DrawSecretSilence") then
			return
		end
		local voice = voices[key]
		if not voice then
			local asset = Sounds.assetId(key)
			if asset == "" then
				return
			end
			local sound = Instance.new("Sound")
			sound.Name = key
			sound.SoundId = asset
			sound.SoundGroup = group
			sound.Parent = folder
			voice = { sound = sound, last = -math.huge, fade = nil }
			voices[key] = voice
		end
		local now = os.clock()
		if now - voice.last < 0.14 then
			return
		end
		voice.last = now
		if voice.fade then
			voice.fade:Cancel()
		end
		local snd = voice.sound
		snd:Stop()
		snd.PlaybackSpeed = speed
		snd.Volume = gain
		snd:Play()
		local fade = TweenService:Create(snd, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, hold), { Volume = 0 })
		voice.fade = fade
		fade:Play()
	end

	-- The regular battle owns music, hit sounds, blocks and result fanfares.
	return function(kind: string, winding: boolean, big: boolean)
		if kind == "Intro" then
			if winding then
				play("mythicRumble", 0.28, pitch, 1.4)
			else
				play("enrage", 0.48, pitch, 1.53)
				play(element, 0.24, 0.92, 1.13)
			end
		elseif kind == "Boss" then
			if winding then
				play("dinoEnter", 0.27, pitch, 0.79)
			else
				play(element, if big then 0.32 else 0.23, if ice then 0.74 else 1.06, 0.84)
			end
		elseif kind == "Result" and winding then
			play("mythicRumble", 0.21, 1.28, 0.7)
		end
	end
end

return RaidFxAudio
