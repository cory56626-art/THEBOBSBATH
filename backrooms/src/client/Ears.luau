--!strict
-- What you hear.  In the same room as you he is EXTREMELY loud: a raw scream and his feet, nothing muffled.  With a wall between you all of him is far
-- quieter, so the moment he comes round the corner it hits you.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Beat = require(Shared:WaitForChild("Beat"))
local Place = require(Shared:WaitForChild("Place"))
local Pools = require(Shared:WaitForChild("Pools"))

local Ears = {}
local METRE = 3
local db = function(v: number): number return 10 ^ (v / 20) end

local group, eq, room
local voice, feet_ -- what comes out of him, and what he walks on: each under its own lid
local run, walk, prowl, scream, hum
local kill, drag, stomp -- the end: up to the drag in one piece, the carpet under you, the lens
local thud -- you, after a fall
local slam, tread -- the last step before he stands still, with room to ring out
local VOICE = 2 -- the lid below lets only so much through at once, and he shares it with his feet
local LOUD: { [string]: number } = { run = 1.6, prowl = 1.7, walk = 2.2, drag = 0.5 } -- all past the top when he is close; the lid keeps it clean.  More than this only squashes the steps flat
local LAST: { [string]: number } = { run = 1.6, prowl = 1.7, walk = 2.2, drag = 0.4 }
local KILL = 4
local FEET = 0.7 -- how loud his feet are next to all the rest of him
local WALL = 23 -- dB a wall takes off him.  Before the lid, which would only turn him up again
local wall = 0 -- 0 same room, 1 a wall between you
local cut = 1 -- the scream's own switch
local tail = 1 -- lets the last footstep ring out, then silence
local playing = ""
local ringing: any = nil
local lastAge = 0
local lastFrom: number? = nil
local was = ""
local stomping = false
local silent = false
local ring: (kind: string, age: number) -> ()

local function sound(name: string, id: number, parent: Instance, looped: boolean, g: SoundGroup): Sound
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = "rbxassetid://" .. id
	s.Looped = looped
	s.Volume = 0
	-- no fading by distance from Roblox: how loud he is comes from the same curve as the test videos
	s.RollOffMode = Enum.RollOffMode.Linear
	s.RollOffMinDistance, s.RollOffMaxDistance = 9000, 10000
	s.SoundGroup = g
	s.Parent = parent
	return s
end

function Ears.load(root: BasePart): { Instance }
	group = Instance.new("SoundGroup")
	group.Name = "Him"
	eq = Instance.new("EqualizerSoundEffect")
	eq.LowGain, eq.MidGain, eq.HighGain = 0, 0, 0
	eq.Priority = 1
	eq.Parent = group
	-- lets everything be pushed right up without cracking
	local function under(name: string, loud: number): SoundGroup
		local g = Instance.new("SoundGroup")
		g.Name, g.Volume = name, loud
		local lid = Instance.new("CompressorSoundEffect")
		lid.Threshold, lid.Ratio, lid.Attack, lid.Release, lid.GainMakeup = -5, 50, 0.001, 0.09, 5.5
		lid.Parent = g
		g.Parent = group
		return g
	end
	voice, feet_ = under("Voice", 1), under("Feet", FEET)
	-- and the two of them together
	local top = Instance.new("CompressorSoundEffect")
	top.Threshold, top.Ratio, top.Attack, top.Release, top.GainMakeup = -0.5, 50, 0.001, 0.09, 0
	top.Priority = 2
	top.Parent = group
	group.Parent = SoundService
	room = Instance.new("SoundGroup")
	room.Name = "Room"
	room.Parent = SoundService

	local feet, mouth = Instance.new("Attachment"), Instance.new("Attachment")
	feet.Position, mouth.Position = Vector3.new(0, 1.2, 0), Vector3.new(0, 7, 0)
	feet.Parent, mouth.Parent = root, root
	run = sound("Run", Assets.run, feet, true, feet_)
	walk = sound("Walk", Assets.walk, feet, true, feet_)
	prowl = sound("Prowl", Assets.prowl, feet, true, feet_)
	slam = sound("Slam", Assets.slam, feet, false, feet_)
	tread = sound("Tread", Assets.tread, feet, false, feet_)
	scream = sound("Scream", Assets.scream, mouth, true, voice)
	kill = sound("Kill", Assets.kill, feet, false, voice)
	drag = sound("Drag", Assets.drag, feet, true, feet_)
	stomp = sound("Stomp", Assets.stomp, SoundService, false, voice)
	hum = sound("Hum", Assets.hum, SoundService, true, room)
	thud = sound("Thud", Assets.drop, SoundService, false, room)
	return { run, walk, prowl, slam, tread, scream, kill, drag, stomp, hum, thud }
end

function Ears.start()
	hum.Volume = 0.05
	hum:Play()
end

-- keep a looping sound exactly where his feet are
local function hold(s: Sound, at: number)
	local length = s.TimeLength
	if length <= 0 then return end
	at %= length
	if not s.IsPlaying then
		s:Play()
		s.TimePosition = at
		s.PlaybackSpeed = 1
		return
	end
	local off = (s.TimePosition - at + length / 2) % length - length / 2
	if math.abs(off) > 0.14 then
		s.TimePosition = at
		s.PlaybackSpeed = 1
	else
		s.PlaybackSpeed = math.abs(off) > 0.025 and (off > 0 and 0.985 or 1.015) or 1
	end
end

local around = { { 0, 0 }, { 5, 0 }, { -5, 0 }, { 0, 5 }, { 0, -5 } }
-- how much wall is between you: straight there, or round the edge of something
local function between(x: number, z: number, hx: number, hz: number): number
	if Place.clear(x, z, hx, hz) then return 0 end
	local open = 0
	for i = 2, 5 do
		local px, pz = hx + around[i][1], hz + around[i][2]
		if Place.clear(hx, hz, px, pz) and Place.clear(x, z, px, pz) then open += 1 end
	end
	return open == 0 and 1 or open == 1 and 0.6 or 0.4
end

-- swaps the loop for the same step on its own
function ring(kind: string, age: number)
	local s = kind == "walk" and tread or slam
	run:Stop()
	walk:Stop()
	prowl:Stop()
	s:Play()
	local gait = kind == "drag" and "run" or kind
	s.TimePosition = Beat[gait].last[Beat.landing(gait, lastAge, lastFrom)] + age
	ringing = s
end

-- him: the Him module.  ear: your camera.  mode, age: what he is doing and for how long
-- having: he has you, and only you hear it from the inside
function Ears.step(dt: number, ear: Vector3, hx: number, hz: number, mode: string, age: number, from: number?, having: boolean?)
	local dx, dz = hx - ear.X, hz - ear.Z
	local d = math.sqrt(dx * dx + dz * dz) / METRE
	local want = (mode == "kill" and having) and 0 or between(ear.X, ear.Z, hx, hz)
	wall += (want - wall) * (1 - math.exp(-dt * (want < wall and 14 or 7)))
	-- a wall makes him quiet more than it makes him dull
	local creeping = mode ~= "run" and mode ~= "kill" and mode ~= "drag" and playing ~= "run"
	eq.HighGain, eq.MidGain, eq.LowGain = -24 * wall, -9 * wall, -3 * wall
	local hush = -WALL * wall ^ 1.3
	local far = hush + (creeping and -math.clamp((d - 3) * 0.75, 0, 30) or -math.clamp((d - 3) * 0.3, 0, 4.5) - math.clamp((d - 20) * 0.32, 0, 20))

	-- the end
	if mode == "kill" then
		if not kill.IsPlaying and age < 3.4 then kill:Play() kill.TimePosition = age end
		if kill.IsPlaying and math.abs(kill.TimePosition - age) > 0.12 then kill.TimePosition = age end
		kill.Volume = KILL * db(having and 0 or far)
		run:Stop()
		walk:Stop()
		prowl:Stop()
		slam:Stop()
		tread:Stop()
		playing, ringing = "", nil
	elseif kill.IsPlaying then
		kill.Volume = KILL * db(far)
	end
	if mode == "drag" then
		if not drag.IsPlaying then drag:Play() end
		drag.Volume = 1.5 * db(-math.clamp((d - 3) * 0.7, 0, 24) + hush) * math.clamp(age / 0.08, 0, 1)
	elseif drag.IsPlaying then
		drag.Volume *= math.exp(-dt / 0.05)
		if drag.Volume < 0.01 then drag:Stop() end
	end
	if mode == "halt" and was == "run" and stomping and age < 0.4 then
		-- somebody else's camera, and you are close enough to hear it
		stomp.Volume = 1.6 * db(far)
		stomp:Play()
	end
	was = mode

	if LOUD[mode] then
		tail, cut = 1, 1
		local s = (mode == "run" or mode == "drag") and run or mode == "prowl" and prowl or walk
		for _, other in { run, walk, prowl } do
			if other ~= s and other.IsPlaying then other:Stop() end
		end
		hold(s, Beat.at(mode == "drag" and "run" or mode, age, from))
		s.Volume = LOUD[mode] * db(mode == "drag" and far * 2.2 or far) * math.clamp(age / 0.05, 0, 1)
		playing, lastAge, lastFrom = mode, age, from
		if ringing then ringing:Stop(); ringing = nil end
	elseif playing ~= "" then
		-- his last step rings out, and before the next one would land there is nothing
		if not ringing then ring(playing, age) end
		local s = ringing :: Sound
		tail = math.clamp(((playing == "walk" and 0.72 or 0.30) + 0.09 - age) / 0.09, 0, 1)
		s.Volume = LAST[playing] * db(far) * tail ^ 1.5
		if tail <= 0 then
			s:Stop()
			playing, ringing = "", nil
		end
	end
	if mode == "run" then
		if not scream.IsPlaying then
			scream:Play()
			scream.TimePosition = 1.7
		end
		scream.Volume = VOICE * db(-math.clamp((d - 3) * 0.33, 0, 5.5) - math.clamp((d - 20) * 0.32, 0, 20) + hush) * math.clamp(age / 0.06, 0, 1)
	elseif scream.IsPlaying then
		cut = math.max(0, cut - dt / 0.02)
		scream.Volume *= cut
		if cut <= 0 then scream:Stop() end
	end
end

-- somebody's end is going on, so the last step of it breaks a camera
function Ears.ending(on: boolean) stomping = on end

-- the instant he touches you the voice is gone
function Ears.taken()
	scream:Stop()
	cut = 0
	wall = 0
	eq.HighGain, eq.MidGain, eq.LowGain = 0, 0, 0
end

-- his foot, your camera, and then not one sound more
function Ears.crushed()
	for _, s in { run, walk, prowl, slam, tread, scream, drag, kill } do s:Stop() end
	cut, playing, ringing = 0, "", nil
	wall = 0
	eq.HighGain, eq.MidGain, eq.LowGain = 0, 0, 0
	stomp.Volume = 2.4
	stomp:Play()
end

-- you have landed at the bottom of one of the pits
function Ears.fell()
	thud.Volume = 1.6
	thud:Play()
end

-- how much the water you stand in holds you back
function Ears.drag(x: number, z: number): number
	local f = Pools.floor(x, z) or 0
	return f < -2 and 0.72 or f < -1 and 0.9 or 1
end

function Ears.quiet(on: boolean)
	silent = on
	hum.Volume = on and 0 or 0.05
end
-- it is the lamps that hum.  away: how far in you are where they don't (the pool rooms, the courtyard), 0 to 1.  lamps: how many of the ones round you are on.  It runs down as they die
function Ears.away(away: number, lamps: number)
	hum.Volume = silent and 0 or 0.05 * (1 - away) * lamps
	hum.PlaybackSpeed = 0.45 + 0.55 * math.sqrt(lamps)
end

Ears.state = function() return { wall = wall, cut = cut, tail = tail, playing = playing, eq = eq, run = run, walk = walk, prowl = prowl, scream = scream, last = ringing, kill = kill, drag = drag, stomp = stomp } end
return Ears
