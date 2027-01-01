--!strict
-- What you hear when you drink Almond Water: a few swallows, and the cap.  Real recordings, out of the sound library Roblox gives every game (Pro Sound Effects)
local SoundService = game:GetService("SoundService")
local Mix = require(script.Parent:WaitForChild("Mix"))
local Sips = {}
-- recording, from, to (seconds), how loud, seconds after the beginning
local PARTS: { { number } } = { { 9117639983, 0.35, 1.7, 1.22, 0 }, { 9114686828, 0.25, 1.0, 0.66, 1.5 } }
local all: { { s: Sound, at: number } } = {}
function Sips.load(): { Instance }
	local out = {}
	for _, r in PARTS do
		local id = r[1]
		local s = Instance.new("Sound")
		s.Name, s.SoundId = "Sip", "rbxassetid://" .. id
		s.PlaybackRegionsEnabled = true
		s.PlaybackRegion = NumberRange.new(r[2], r[3])
		s.Volume = r[4]
		s.SoundGroup = Mix.all
		s.Parent = SoundService
		table.insert(all, { s = s, at = r[5] })
		table.insert(out, s)
	end
	return out
end
function Sips.play()
	for _, q in all do
		task.delay(q.at, function()
			q.s:Stop()
			q.s:Play()
		end)
	end
end
return Sips
