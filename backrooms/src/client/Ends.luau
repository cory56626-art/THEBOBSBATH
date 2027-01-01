--!strict
-- What the three ends sound like.  Nearly all of it is recordings out of the sound library Roblox gives every game (Pro Sound Effects): celery being twisted, dry bone
-- cracks, cloth tearing, somebody dropping on a carpet.  The bass under it is our own.  Every piece of them starts at its moment in the kill, so they never drift apart.
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Place = require(Shared:WaitForChild("Place"))

local Mix = require(script.Parent:WaitForChild("Mix"))
local Ends = {}
local OWN = Assets.kill
-- recording, from (seconds), how fast, how loud, seconds after the touch, how long, and what its low, middle and high parts get, in dB
local SCORES: { [string]: { { number } } } = {
	-- he takes your head (Kill)
	rip = {
		{ OWN, 0, 1, 1, 0, 0.8, 0, 0, 0 },
		{ 9113734643, 5.3, 0.6, 5.1, 1.09, 0.3, 1, 0, -5 }, { 9113546532, 0, 0.8, 1, 1.12, 0.26, 2, 0, -4 },
		{ 9113734643, 4.1, 0.667, 6.3, 1.39, 0.3, 1, 0, -5 }, { 9113547039, 0.6, 0.78, 1.1, 1.42, 0.3, 2, 0, -4 },
		{ 9113545555, 1.07, 0.8, 2, 1.74, 0.44, 3, 0, -3 }, { 9113542363, 0.05, 0.7, 1.6, 1.79, 0.28, 4, 0, -3 }, { 9113835765, 0, 0.62, 2.2, 1.8, 0.56, 0, 2, -4 }, { OWN, 1.95, 0.82, 0.55, 1.8, 0.55, 0, -4, -10 },
		{ 9113479620, 0.53, 1, 0.55, 2.3, 0.3, 2, 0, -4 }, { 9113479635, 0.33, 0.92, 1.5, 2.87, 0.75, 3, 0, -3 }, { OWN, 1.95, 1, 0.28, 2.89, 0.5, 0, -4, -10 },
		{ 9113479635, 0.33, 1.45, 0.7, 4.22, 0.4, 0, 0, -3 }, -- and that was your head (you don't hear it)
	},
	-- the Familiar has you (Tall): over before you know it
	snap = {
		{ OWN, 0, 1.1, 1, 0, 0.16, 0, 0, 0 }, { 9113542363, 0.07, 0.85, 2.2, 0.1, 0.16, 3, 0, -2 }, { 9113541344, 0.95, 0.85, 1.8, 0.11, 0.17, 3, 0, -2 }, { OWN, 1.95, 1, 0.8, 0.11, 0.17, 2, -3, -8 },
		{ 9113479635, 0.33, 0.92, 1.3, 0.96, 0.75, 3, 0, -3 },
	},
	-- the Still Life puts you into the floor (Grip).  His scream is his own affair (Howl)
	slam = {
		{ OWN, 0, 1, 1, 0, 0.6, 2, 0, -2 }, { 9113546532, 0, 0.8, 1.2, 0.1, 0.26, 2, 0, -4 }, { 9113547039, 0.6, 0.78, 1, 0.36, 0.3, 2, 0, -4 },
		{ 9113734643, 5.3, 0.55, 3.2, 1.25, 0.3, 1, 0, -6 }, { 9113546532, 0, 0.66, 1.3, 2.52, 0.36, 3, 0, -5 },
		{ OWN, 0, 0.72, 1.8, 2.9, 1.1, 5, 0, -6 }, { 9113479635, 0.33, 0.7, 3, 2.91, 0.9, 6, 0, -3 }, { 9113542363, 0.05, 0.66, 2.4, 2.91, 0.3, 4, 0, -2 }, { 9113545555, 1.07, 0.75, 1.9, 2.93, 0.44, 3, 0, -4 }, { OWN, 1.95, 0.7, 1, 2.91, 0.8, 4, -4, -9 },
		{ 9113479620, 0.53, 0.8, 0.9, 3.52, 0.34, 4, 0, -5 },
	},
}
type Voice = { s: Sound, eq: EqualizerSoundEffect, r: { number }, on: boolean }
local voices: { [string]: { Voice } } = {}
local WALL = 20 -- dB a wall takes off
local IN, OUT = 0.004, 0.1

function Ends.load(): { Instance }
	local group = Instance.new("SoundGroup")
	group.Name = "Ends"
	local lid = Instance.new("CompressorSoundEffect")
	lid.Threshold, lid.Ratio, lid.Attack, lid.Release, lid.GainMakeup = -4, 50, 0.001, 0.09, 4.5
	lid.Parent = group
	group.Parent = Mix.him
	local out: { Instance } = { group }
	for name, score in SCORES do
		voices[name] = {}
		for _, r in score do
			local s = Instance.new("Sound")
			local id = r[1]
			s.Name, s.SoundId = "End", "rbxassetid://" .. id
			s.PlaybackRegionsEnabled = true
			s.PlaybackRegion = NumberRange.new(r[2], r[2] + r[6] * r[3] + 0.05)
			s.PlaybackSpeed, s.Volume, s.SoundGroup = r[3], 0, group
			local eq = Instance.new("EqualizerSoundEffect")
			eq.LowGain, eq.MidGain, eq.HighGain = r[7], r[8], r[9]
			eq.Parent = s
			s.Parent = SoundService
			table.insert(voices[name], { s = s, eq = eq, r = r, on = false })
			table.insert(out, s)
		end
	end
	return out
end

-- once a frame, u seconds after the touch.  at: where it happens.  mine: it is happening to you, and you hear it from the inside
function Ends.step(name: string, u: number, at: Vector3, ear: Vector3, mine: boolean)
	local d = mine and 0 or math.max(0, (at - ear).Magnitude - 9) / 3
	local wall = not mine and not Place.clear(ear.X, ear.Z, at.X, at.Z)
	local loud = 10 ^ ((-math.clamp(d * 0.6, 0, 40) - (wall and WALL or 0)) / 20)
	for _, v in voices[name] do
		local r = v.r
		local k = u - r[5]
		if k < 0 or k > r[6] then
			if v.on and k < 0 then v.on = false end
			v.s.Volume = 0
			continue
		end
		if not v.on then
			v.on = true
			v.s:Stop()
			if k < 0.3 then v.s:Play() end
		end
		v.eq.HighGain = r[9] + (wall and -24 or 0)
		v.s.Volume = r[4] * loud * math.clamp(k / IN, 0, 1) * math.clamp((r[6] - k) / OUT, 0, 1)
	end
end
-- and not one sound more
function Ends.hush()
	for _, score in voices do
		for _, v in score do
			v.on = false
			v.s.Volume = 0
			v.s:Stop()
		end
	end
end
Ends.SCORES = SCORES
return Ends
