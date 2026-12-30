--!strict
-- What you hear.  When he chases you he is EXTREMELY loud, and his feet are louder than his voice: he has no mouth, so his scream only comes out through his skin.
-- His steps are never muffled in the same room.  With a wall between you all of him is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Beat = require(Shared:WaitForChild("Beat"))
local Place = require(Shared:WaitForChild("Place"))
local Pace = require(Shared:WaitForChild("Pace"))
local Pools = require(Shared:WaitForChild("Pools"))

local Ears = {}
local METRE = 3
local db = function(v: number): number return 10 ^ (v / 20) end

local group, eq, room
local floor -- everything his feet do goes through here first
local run, walk, prowl, scream, hum
local kill, drag, stomp -- the end: up to the drag in one piece, the carpet under you, the lens
local slam, tread -- the last step before he stands still, with room to ring out
local VOICE = 2 -- the lid below lets only so much through at once: what his voice gives up, his feet get
local LOUD: { [string]: number } = { run = 3.6, prowl = 0.6, walk = 0.6, drag = 1.1 } -- (2.6, .38, .36, .8 without BASS in tools/sounds.py) well past the top when he runs; the lid keeps it clean.  The creeping stays under it, so near and far really sound near and far
local LAST: { [string]: number } = { run = 3.5, prowl = 0.6, walk = 0.7, drag = 0.6 } -- (2.6, .38, .65, .45)
local WEIGHT = 5 -- dB more of the part of a step that a phone or a tablet can play.  The deepest part of it they can't
local steps: { Sound } = {}
local hard: { Sound } = {} -- the same shoes on wet tiles, with the hall answering
-- your legs in the water.  Real ones: "Water Wading, Walking Through Shallow Pool", from the sound library Roblox gives every game (Pro Sound Effects)
-- which recording, from when to when, how loud, how fast
local WADING: { [string]: { { number } } } = {
	waist = { { 9120609785, 0.10, 1.50, 0.8, 1 }, { 9120609785, 1.54, 2.60, 1.9, 1 }, { 9120609785, 2.60, 3.62, 1.4, 1 }, { 9120609785, 3.98, 5.05, 2, 1 }, { 9120609820, 0.55, 1.75, 0.95, 0.96 } },
	ankle = { { 9120609739, 0.18, 1.05, 4.6, 1.12 }, { 9120609652, 0.20, 1.45, 1.4, 1.34 }, { 9120609628, 1.05, 1.90, 1.5, 1.3 }, { 9120609785, 1.54, 2.50, 1.9, 1.5 }, { 9120609785, 3.98, 4.95, 2, 1.46 } },
}
local wading: { [string]: { { s: Sound, take: { number }, loud: number } } } = { waist = {}, ankle = {} }
local lastWade = 0
local wall = 0 -- 0 same room, 1 a wall between you
local cut = 1 -- the scream's own switch
local tail = 1 -- lets the last footstep ring out, then silence
local playing = ""
local ringing: any = nil
local lastAge = 0
local lastStep, stride = 0, 0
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
	local lid = Instance.new("CompressorSoundEffect")
	lid.Threshold, lid.Ratio, lid.Attack, lid.Release, lid.GainMakeup = -5, 50, 0.001, 0.09, 5.5
	lid.Priority = 2
	lid.Parent = group
	group.Parent = SoundService
	floor = Instance.new("SoundGroup")
	floor.Name = "Feet"
	local press = Instance.new("EqualizerSoundEffect")
	press.LowGain, press.MidGain, press.HighGain = 0, WEIGHT, 0
	press.Parent = floor
	floor.Parent = group
	room = Instance.new("SoundGroup")
	room.Name = "Room"
	room.Parent = SoundService

	local feet, mouth = Instance.new("Attachment"), Instance.new("Attachment")
	feet.Position, mouth.Position = Vector3.new(0, 1.2, 0), Vector3.new(0, 7, 0)
	feet.Parent, mouth.Parent = root, root
	run = sound("Run", Assets.run, feet, true, floor)
	walk = sound("Walk", Assets.walk, feet, true, floor)
	prowl = sound("Prowl", Assets.prowl, feet, true, floor)
	slam = sound("Slam", Assets.slam, feet, false, floor)
	tread = sound("Tread", Assets.tread, feet, false, floor)
	scream = sound("Scream", Assets.scream, mouth, true, group)
	kill = sound("Kill", Assets.kill, feet, false, group)
	drag = sound("Drag", Assets.drag, feet, true, group)
	stomp = sound("Stomp", Assets.stomp, SoundService, false, group)
	hum = sound("Hum", Assets.hum, SoundService, true, room)
	for i = 1, 8 do
		local s = sound("Step", Assets.steps, SoundService, false, room)
		s.PlaybackRegionsEnabled = true
		s.PlaybackRegion = NumberRange.new((i - 1) * 0.5, i * 0.5 - 0.02)
		steps[i] = s
	end
	local tiles = Instance.new("SoundGroup")
	tiles.Name = "Tiles"
	local bright = Instance.new("EqualizerSoundEffect")
	bright.LowGain, bright.MidGain, bright.HighGain = -9, 1, 7
	bright.Priority = 1
	bright.Parent = tiles
	local echo = Instance.new("ReverbSoundEffect")
	echo.DecayTime, echo.Density, echo.Diffusion, echo.DryLevel, echo.WetLevel = 2.4, 1, 1, 0, -13
	echo.Priority = 2
	echo.Parent = tiles
	tiles.Parent = SoundService
	for i = 1, 8 do
		local s = steps[i]:Clone()
		s.Name = "Tile"
		s.SoundGroup = tiles
		s.Parent = SoundService
		hard[i] = s
	end
	local pool = Instance.new("SoundGroup")
	pool.Name = "Wading"
	local hall = echo:Clone()
	hall.WetLevel = -16
	hall.Parent = pool
	pool.Parent = SoundService
	local need: { Instance } = { run, walk, prowl, slam, tread, scream, kill, drag, stomp, hum, steps[1] }
	for kind, list in WADING do
		for i, take in list do
			local s = sound("Wade", take[1], SoundService, false, pool)
			s.PlaybackRegionsEnabled = true
			s.PlaybackRegion = NumberRange.new(take[2], take[3])
			wading[kind][i] = { s = s, take = take, loud = 0 }
			table.insert(need, s)
		end
	end
	return need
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
	-- creeping behind a wall keeps a little more of itself, or there would be nothing left to hear
	local creeping = mode ~= "run" and mode ~= "kill" and mode ~= "drag" and playing ~= "run"
	eq.HighGain = (creeping and -30 or -52) * wall
	eq.MidGain = (creeping and -9 or -20) * wall
	eq.LowGain = -1 * wall
	local far = creeping and -math.clamp((d - 2) * 0.8, 0, 36) - 2 * wall or -math.clamp((d - 3) * 0.3, 0, 4.5) - math.clamp((d - 20) * 0.32, 0, 20) - 4 * wall

	-- the end
	if mode == "kill" then
		if not kill.IsPlaying and age < 3.4 then kill:Play() kill.TimePosition = age end
		if kill.IsPlaying and math.abs(kill.TimePosition - age) > 0.12 then kill.TimePosition = age end
		kill.Volume = 2.4 * db(having and 0 or far)
		run:Stop()
		walk:Stop()
		prowl:Stop()
		slam:Stop()
		tread:Stop()
		playing, ringing = "", nil
	elseif kill.IsPlaying then
		kill.Volume = 2.4 * db(far)
	end
	if mode == "drag" then
		if not drag.IsPlaying then drag:Play() end
		drag.Volume = 1.5 * db(-math.clamp((d - 3) * 0.7, 0, 24) - 5 * wall) * math.clamp(age / 0.08, 0, 1)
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
		scream.Volume = VOICE * db(-math.clamp((d - 3) * 0.33, 0, 5.5) - math.clamp((d - 20) * 0.32, 0, 20) - 4 * wall) * math.clamp(age / 0.06, 0, 1)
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

-- how much the water you stand in holds you back
function Ears.drag(x: number, z: number): number
	local f = Pools.floor(x, z) or 0
	return f < -2 and 0.72 or f < -1 and 0.9 or 1
end

-- your own feet: soft on the carpet, wet on the tiles, and through the water
function Ears.walk(dt: number, speed: number, x: number, z: number)
	-- no recording ends with a click
	for _, list in wading do
		for _, w in list do
			if w.loud > 0 then
				local left = (w.take[3] - w.s.TimePosition) / w.take[5]
				w.s.Volume = w.loud * math.clamp(left / 0.22, 0, 1)
				if not w.s.IsPlaying then w.loud = 0 end
			end
		end
	end
	local deep = Pools.floor(x, z)
	local loud = speed > Pace.loud * Ears.drag(x, z)
	if speed < 1.5 then
		stride = 0.6
		return
	end
	stride += speed * dt / (loud and 6.6 or 5)
	if stride >= 1 then
		stride -= 1
		if deep and deep < -1 then
			local waist = deep < -2
			local list = waist and wading.waist or wading.ankle
			local k = math.random(1, #list - 1)
			if k >= lastWade then k += 1 end
			lastWade = k
			local w = list[k]
			w.loud = w.take[4] * (waist and (loud and 1.35 or 0.8) or (loud and 0.95 or 0.5)) * (0.85 + math.random() * 0.3)
			w.s.Volume = w.loud
			w.s.PlaybackSpeed = w.take[5] * (0.95 + math.random() * 0.1) * (loud and 1.1 or 1)
			w.s:Play()
			return
		end
		local i = math.random(1, 7)
		if i >= lastStep then i += 1 end
		lastStep = i
		local s = (deep and hard or steps)[i]
		s.Volume = loud and 0.55 or 0.28
		s.PlaybackSpeed = 0.94 + math.random() * 0.12
		s:Play()
	end
end

function Ears.quiet(on: boolean)
	silent = on
	hum.Volume = on and 0 or 0.05
end
-- the lamps in the pool rooms don't hum.  wet: how far in you are, 0 to 1
function Ears.away(wet: number)
	hum.Volume = silent and 0 or 0.05 * (1 - wet)
end

Ears.state = function() return { wall = wall, cut = cut, tail = tail, playing = playing, eq = eq, run = run, walk = walk, prowl = prowl, scream = scream, last = ringing, kill = kill, drag = drag, stomp = stomp } end
return Ears
