--!strict
-- What a door sounds like: the latch and the thud when it opens or shuts, and all of it at once when he comes through.  Real recordings, out of the sound library Roblox
-- gives every game (Pro Sound Effects).  Behind a wall it is quieter and duller, like everything else.
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Place = require(Shared:WaitForChild("Place"))
local Mix = require(script.Parent:WaitForChild("Mix"))
local Creaks = {}
-- Each time one of the ways it can sound.  recording, from, to (seconds), how fast, how loud, under 400 / up to 4000 / above that in dB, seconds after the beginning
local TAKES: { [string]: { { { any } } } } = {
	open = { { { 9114829600, 0.02, 0.95, 1, 1.36, { 0, 0, 0 }, 0 } }, { { 9114829767, 0.1, 0.95, 1, 1.01, { 0, 0, 0 }, 0 } } },
	shut = { { { 9114829489, 0.38, 1.5, 1, 0.97, { 0, 0, 0 }, 0 } }, { { 9114829386, 0.45, 1.5, 1, 0.77, { 0, 0, 0 }, 0 } } },
	-- locked: the handle goes down, the door knocks against its frame two or three times, and the handle comes up again
	locked = {
		{ { 9114829600, 0.37, 0.5, 1, 1.5, { 0, 0, 0 }, 0 }, { 9114829386, 0.735, 0.83, 0.92, 0.42, { 2, 0, -3 }, 0.17 }, { 9114829489, 0.54, 0.64, 0.95, 0.6, { 2, 0, -3 }, 0.31 }, { 9114829386, 0.735, 0.83, 0.88, 0.34, { 2, 0, -3 }, 0.47 }, { 9114829386, 0.9, 1.02, 1, 1.2, { 0, 0, 0 }, 0.62 } },
		{ { 9114829767, 0.6, 0.72, 1, 1.3, { 0, 0, 0 }, 0 }, { 9114829489, 0.54, 0.64, 0.9, 0.62, { 2, 0, -3 }, 0.14 }, { 9114829386, 0.735, 0.83, 0.97, 0.4, { 2, 0, -3 }, 0.3 }, { 9114829489, 0.89, 1, 1, 1.3, { 0, 0, 0 }, 0.5 } },
	},
	-- one blow, and all of it comes apart
	smash = { { { 9113647302, 0.3, 1.6, 1, 1.47, { 0, 0, 0 }, 0 }, { 9120829193, 0.22, 2.9, 0.92, 0.61, { 2, 0, -5 }, 0.015 } } },
}
local LOUD: { [string]: number } = { open = 1.3, shut = 1.3, smash = 1.7, locked = 1.3 }
local FAR: { [string]: number } = { open = 70, shut = 110, smash = 400, locked = 60 } -- studs you hear it from
type Voice = { s: Sound, eq: EqualizerSoundEffect, r: { any } }
type Set = { at: Attachment, voices: { Voice }, kind: string, busy: number }
local sets: { Set } = {}
local group: SoundGroup

local function make(kind: string, take: number): Set
	local at = Instance.new("Attachment")
	at.Name = "Creak"
	local out = {}
	for _, r in TAKES[kind][take] do
		local s = Instance.new("Sound")
		local id: number = r[1]
		s.Name, s.SoundId = "Creak", "rbxassetid://" .. id
		s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, kind == "smash" and 30 or 9, FAR[kind]
		s.SoundGroup = group
		s.PlaybackRegionsEnabled = true
		s.PlaybackRegion = NumberRange.new(r[2], r[3])
		local eq = Instance.new("EqualizerSoundEffect")
		eq.Parent = s
		s.Parent = at
		table.insert(out, { s = s, eq = eq, r = r })
	end
	return { at = at, voices = out, kind = kind, busy = 0 }
end
-- four of each, so two doors at once are no trouble, and the same one never comes twice in a row
function Creaks.load(): { Instance }
	group = Instance.new("SoundGroup")
	group.Name = "Doors"
	group.Parent = Mix.all
	local out = {}
	for _, kind in { "open", "shut", "smash", "locked" } do
		for i = 1, 4 do
			local q = make(kind, (i - 1) % #TAKES[kind] + 1)
			q.at.Parent = workspace.Terrain
			table.insert(sets, q)
			if i <= #TAKES[kind] then for _, v in q.voices do table.insert(out, v.s) end end
		end
	end
	return out
end
function Creaks.play(kind: string, at: BasePart)
	local now = os.clock()
	local best: Set? = nil
	for _, q in sets do if q.kind == kind and (not best or q.busy < best.busy) then best = q end end
	if not best then return end
	local p, eye = at.Position, workspace.CurrentCamera.CFrame.Position
	-- from your side of it: the door itself is no wall
	local off = Vector3.new(eye.X - p.X, 0, eye.Z - p.Z)
	local near = off.Magnitude > 1.5 and p + off.Unit * 1.2 or p
	local wall = off.Magnitude > 3 and not Place.clear(eye.X, eye.Z, near.X, near.Z)
	best.busy = now
	best.at.Position = p
	local v = 1 + (math.random() - 0.5) * 0.08 -- never twice exactly the same
	for _, q in best.voices do
		local r, tone = q.r, q.r[6]
		q.s.Volume = r[5] * LOUD[kind] * (wall and (kind == "smash" and 0.5 or 0.35) or 1)
		q.s.PlaybackSpeed = r[4] * v
		q.eq.LowGain, q.eq.MidGain, q.eq.HighGain = tone[1], tone[2] - (wall and 5 or 0), tone[3] - (wall and 16 or 0)
		task.delay(r[7], function()
			q.s:Stop()
			q.s:Play()
		end)
	end
end
return Creaks
