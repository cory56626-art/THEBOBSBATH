--!strict
-- What a door sounds like: the latch and the thud when it opens or shuts, and all of it at once when he comes through.  Put together on the spot out of recordings
-- the game already has.  Behind a wall it is quieter and duller, like everything else.
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Place = require(Shared:WaitForChild("Place"))
local Creaks = {}
-- recording, from, to (0: as long as it is), how fast, how loud, under 400 / up to 4000 / above that in dB, seconds after the beginning
local TAKES: { [string]: { { any } } } = {
	open = {
		{ 9118248653, 0, 0.2, 1.5, 0.45, { -8, 2, -2 }, 0 },
		{ 9118249165, 0, 0.2, 1.15, 0.5, { -4, 2, -6 }, 0.07 },
		{ 9114523636, 0, 0, 0.62, 0.4, { 2, -4, -14 }, 0.44 },
	},
	shut = {
		{ 9114523629, 0, 0, 0.66, 1.5, { 3, 0, -8 }, 0 },
		{ 9118248881, 0, 0.2, 0.8, 0.7, { 0, 3, -16 }, 0.004 },
		{ 9118248653, 0, 0.2, 1.45, 0.4, { -8, 2, -12 }, 0.075 },
	},
	smash = {
		{ Assets.drop, 0, 0, 0.9, 1.6, { 3, 0, -2 }, 0 },
		{ Assets.stomp, 0, 0.9, 0.9, 0.9, { 0, 2, -3 }, 0.01 },
		{ 9118249853, 0, 0.2, 0.62, 1.3, { 2, 4, -6 }, 0 },
		{ 9118250192, 0, 0.2, 0.9, 0.8, { -6, 3, -6 }, 0.3 },
		{ 9118250628, 0, 0.2, 1.05, 0.6, { -6, 3, -6 }, 0.41 },
		{ 9118250949, 0, 0.2, 0.85, 0.7, { -6, 3, -6 }, 0.47 },
		{ 9118247951, 0, 0.2, 1.2, 0.5, { -6, 3, -6 }, 0.6 },
	},
}
local LOUD: { [string]: number } = { open = 1.5, shut = 1.3, smash = 2.4 }
local FAR: { [string]: number } = { open = 70, shut = 110, smash = 400 } -- studs you hear it from
type Voice = { s: Sound, eq: EqualizerSoundEffect, r: { any } }
type Set = { at: Attachment, voices: { Voice }, kind: string, busy: number }
local sets: { Set } = {}
local group: SoundGroup

local function make(kind: string): Set
	local at = Instance.new("Attachment")
	at.Name = "Creak"
	local out = {}
	for _, r in TAKES[kind] do
		local s = Instance.new("Sound")
		local id: number = r[1]
		s.Name, s.SoundId = "Creak", "rbxassetid://" .. id
		s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, kind == "smash" and 30 or 9, FAR[kind]
		s.SoundGroup = group
		if r[3] > 0 then
			s.PlaybackRegionsEnabled = true
			s.PlaybackRegion = NumberRange.new(r[2], r[3])
		end
		local eq = Instance.new("EqualizerSoundEffect")
		eq.Parent = s
		s.Parent = at
		table.insert(out, { s = s, eq = eq, r = r })
	end
	return { at = at, voices = out, kind = kind, busy = 0 }
end
-- three of each, so two doors at once are no trouble
function Creaks.load(): { Instance }
	group = Instance.new("SoundGroup")
	group.Name = "Doors"
	group.Parent = SoundService
	local out = {}
	for _, kind in { "open", "shut", "smash" } do
		for i = 1, 3 do
			local q = make(kind)
			q.at.Parent = workspace.Terrain
			table.insert(sets, q)
			if i == 1 then for _, v in q.voices do table.insert(out, v.s) end end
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
	best.busy = now + 1.5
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
