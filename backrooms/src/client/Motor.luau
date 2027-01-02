--!strict
-- The little motor in the camcorder in your hand, and the hiss of the tape.  You hear it all the time, wherever you are, and hardly notice it until it is gone.
-- Off in the settings (Options).  Two recordings the owner of the game picked ("buzz_1"), out of the sound library Roblox gives every game (Pro Sound Effects): the motor of a small old computer, and a television without a picture
local SoundService = game:GetService("SoundService")
local Mix = require(script.Parent:WaitForChild("Mix"))
local Motor = { on = true, much = 0 }
-- recording, the steady part of it (from, to, in seconds), how loud, and under 400 / up to 4000 / above that in dB
local TAKES = { { 9117868129, 20, 33.5, 1.8, { -3, 3, 0 } }, { 9126097384, 3, 17, 0.05, { -16, -2, 2 } } }
-- the motor of the lens ("zoom_1", picked by the owner too): a small soft one, and a little higher on its way out.  recording, from, to, how fast, how fast going out, how loud
local LENS = { 9119275750, 0.35, 2.9, 0.8, 0.864, 0.9 }
local lens: Sound
local turning = 0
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
	lens = Instance.new("Sound")
	local id = LENS[1]
	lens.Name, lens.SoundId = "Lens", "rbxassetid://" .. id
	lens.Looped, lens.Volume, lens.PlaybackRegionsEnabled = true, 0, true
	lens.PlaybackRegion, lens.LoopRegion = NumberRange.new(LENS[2], LENS[3]), NumberRange.new(LENS[2], LENS[3])
	lens.SoundGroup = Mix.all -- (the slider for the buzz is not for this one)
	lens.Parent = SoundService
	table.insert(out, lens)
	return out
end
-- once a frame.  go: how fast the lens is moving (Zoom)
function Motor.lens(dt: number, go: number)
	local on = math.abs(go) > 0.06
	turning = math.clamp(turning + (on and dt / 0.05 or -dt / 0.09), 0, 1)
	if on then lens.PlaybackSpeed = go > 0 and LENS[4] or LENS[5] end
	lens.Volume = LENS[6] * turning
	if turning > 0 and not lens.IsPlaying then lens:Play() elseif turning <= 0 and lens.IsPlaying then lens:Stop() end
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
