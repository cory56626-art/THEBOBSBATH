--!strict
-- The little motor in the camcorder in your hand, and the hiss of the tape.  You hear it all the time, wherever you are, and hardly notice it until it is gone.
-- Off in the settings (Options).  Two recordings the owner of the game picked ("buzz_1"), out of the sound library Roblox gives every game (Pro Sound Effects): the motor of a small old computer, and a television without a picture
local SoundService = game:GetService("SoundService")
local Mix = require(script.Parent:WaitForChild("Mix"))
local Motor = { on = true, much = 0 }
-- recording, the steady part of it (from, to, in seconds), how loud, and under 400 / up to 4000 / above that in dB
local TAKES = { { 9117868129, 20, 33.5, 1.8, { -3, 3, 0 } }, { 9126097384, 3, 17, 0.05, { -16, -2, 2 } } }
local voices: { { s: Sound, t: { any } } } = {}

function Motor.load(): { Instance }
	local out = {}
	for _, t in TAKES do
		for i = 1, 2 do
			local s = Instance.new("Sound")
			local id: number = t[1]
			s.Name, s.SoundId = "Motor", "rbxassetid://" .. id
			s.Looped, s.Volume = true, 0
			s.PlaybackRegionsEnabled = true
			s.PlaybackRegion, s.LoopRegion = NumberRange.new(t[2], t[3]), NumberRange.new(t[2], t[3])
			local eq = Instance.new("EqualizerSoundEffect")
			eq.LowGain, eq.MidGain, eq.HighGain = t[5][1], t[5][2], t[5][3]
			eq.Parent = s
			s.SoundGroup = Mix.tape
			s.Parent = SoundService
			table.insert(voices, { s = s, t = t })
			if i == 1 then table.insert(out, s) end
		end
	end
	return out
end
-- once a frame.  running: there is a tape in it
function Motor.step(dt: number, running: boolean)
	local want = (Motor.on and running) and 1 or 0
	Motor.much += math.clamp(want - Motor.much, -dt / 0.25, dt / 0.6)
	for i, v in voices do
		local s, t = v.s, v.t
		if Motor.much <= 0 then
			if s.IsPlaying then s:Stop() end
			continue
		end
		local long = t[3] - t[2]
		if not s.IsPlaying then
			s:Play()
			s.TimePosition = t[2] + (i % 2 == 0 and long / 2 or 0)
		end
		local at = s.TimePosition
		if at > t[3] + 0.2 or at < t[2] - 0.2 then s.TimePosition = t[2] end
		-- each of them is silent where it starts again, and the other one is at its loudest then: no seam
		s.Volume = t[4] * Motor.much * math.sin(math.pi * math.clamp((s.TimePosition - t[2]) / long, 0, 1))
	end
end
Motor.state = function() return voices end
return Motor
