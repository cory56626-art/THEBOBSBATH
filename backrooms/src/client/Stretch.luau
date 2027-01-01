--!strict
-- What it sounds like when the Familiar stops pretending: it is pulled longer four times, and every time something in it gives.  Celery being twisted until it breaks, slowed down:
-- real recordings, out of the sound library Roblox gives every game (Pro Sound Effects).  Behind a wall it is quieter and duller, like everything else.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Place = require(Shared:WaitForChild("Place"))
local Mix = require(script.Parent:WaitForChild("Mix"))
local Stretch = {}
local LOUD, FAR = 1.25, 120 -- how loud, and how many studs off you still hear it
local IN, OUT = 0.02, 0.16 -- seconds
-- recording, from (seconds), how fast, how loud, seconds after the beginning, how long it goes on
local PULLS: { { number } } = {
	{ 9113734643, 5.3, 0.6, 5.1, 0, 0.36 }, { 9113734643, 4.1, 0.667, 6.31, 0.27, 0.38 }, { 9113734643, 5.6, 0.733, 2.07, 0.55, 0.42 }, { 9113734643, 5.6, 0.8, 1.51, 0.86, 0.75 },
	{ 9113734503, 6.2, 0.55, 1.21, 0.04, 0.36 }, { 9113734503, 5.5, 0.6, 3.55, 0.31, 0.38 }, { 9113734503, 6.6, 0.65, 1.52, 0.59, 0.42 }, { 9113734503, 6.0, 0.7, 1, 0.9, 0.75 },
}
type Voice = { s: Sound, eq: EqualizerSoundEffect, r: { number }, on: boolean }
local voices: { Voice } = {}
local at: Attachment? = nil
local since, loud = -math.huge, 1

function Stretch.load(): { Instance }
	local a = Instance.new("Attachment")
	a.Name = "Stretch"
	local out = {}
	for _, r in PULLS do
		local s = Instance.new("Sound")
		local id = r[1]
		s.Name, s.SoundId = "Pull", "rbxassetid://" .. id
		s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 11, FAR
		s.PlaybackRegionsEnabled = true
		s.PlaybackRegion = NumberRange.new(r[2], r[2] + r[6] * r[3] + 0.05)
		s.PlaybackSpeed, s.Volume, s.SoundGroup = r[3], 0, Mix.him
		local eq = Instance.new("EqualizerSoundEffect")
		eq.LowGain, eq.MidGain, eq.HighGain = 1, 0, -5
		eq.Parent = s
		s.Parent = a
		table.insert(voices, { s = s, eq = eq, r = r, on = false })
		table.insert(out, s)
	end
	a.Parent = workspace.Terrain
	at = a
	return out
end
-- it begins.  how: 1 when it grows, less when it is pulled back into shape
function Stretch.play(now: number, how: number)
	since, loud = now, how
	for _, v in voices do v.on = false end
end
-- once a frame.  p: where it stands
function Stretch.step(now: number, p: Vector3, ear: Vector3)
	local u = now - since
	if u > 2 or not at then return end
	at.Position = p
	local wall = not Place.clear(ear.X, ear.Z, p.X, p.Z)
	for _, v in voices do
		local r = v.r
		local k = u - r[5]
		if k >= 0 and not v.on then
			v.on = true
			v.s:Stop()
			v.s:Play()
		end
		v.eq.MidGain, v.eq.HighGain = wall and -5 or 0, wall and -21 or -5
		v.s.Volume = k < 0 and 0 or r[4] * LOUD * loud * (wall and 0.35 or 1) * math.clamp(k / IN, 0, 1) * math.clamp((r[6] - k) / OUT, 0, 1)
	end
end
return Stretch
