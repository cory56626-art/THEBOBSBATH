--!strict
--!native
-- What the Still Life sounds like.  His steps: three recordings and one of our own on top of each other, torn a little, so heavy that you hear them through the whole office.
-- And his scream, which never takes a breath: one recording is still screaming when the next one comes in (Howls says how fast and how loud each of them is at every moment, so it stays one voice).
-- In the same room as you nothing is held back.  Behind a wall he is far quieter, and duller
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Assets = require(Shared:WaitForChild("Assets"))
local Place = require(Shared:WaitForChild("Place"))
local Howls = require(script.Parent:WaitForChild("Howls"))
local Mix = require(script.Parent:WaitForChild("Mix"))
local Howl = {}
local WALL = 19 -- dB a wall takes off him
local STEPS, SCREAM, LOW = 1.25, 1.05, 0.38 -- how loud: his feet, the voice, and the second one under it
local TEAR, LOWTEAR = 2.1, 2 -- how hard they are driven into being torn
local ROUGH = 0.17 -- the same voice once more, an eighth higher: together they grate
local WALK, RUN = 0.8, 0.34 -- seconds one step rings on
local FAST = 11 -- studs a second: from here on it is a running step
local VARY = { 1, 0.95, 1.04, 0.98, 0.92, 1.02 }
local LAYER = { own = 1, shale = 10 ^ (-5 / 20), roof = 10 ^ (-14 / 20), deep = 10 ^ (-4 / 20) }
local DOWN = 0.408 -- all four of them together, before they are torn

local all: SoundGroup, dull: EqualizerSoundEffect, steps: SoundGroup, voices: SoundGroup
local wall, shout = 0, 0
Howl.wall = function(): number return wall end
type Take = { q: any, s: Sound, twin: Sound?, on: boolean }
type Voice = { takes: { Take }, round: number, at: number, loud: number }
local high: Voice, low: Voice
type Layer = { s: Sound, loud: number, at: number, long: number, speed: number }
local own: { Sound }, shale: { Sound }, roof: { Sound }, deep: { Sound } = {}, {}, {}, {}
local ringing: { [Sound]: Layer } = {}
local count = 0

local function group(name: string, parent: Instance, loud: number): SoundGroup
	local g = Instance.new("SoundGroup")
	g.Name, g.Volume = name, loud
	g.Parent = parent
	return g
end
local function tone(g: SoundGroup, a: number, b: number, c: number): EqualizerSoundEffect
	local e = Instance.new("EqualizerSoundEffect")
	e.LowGain, e.MidGain, e.HighGain = a, b, c
	e.Parent = g
	return e
end
-- cleaned first, then torn, then given its colour: one group in the other, so that it is always in this order
local function chain(name: string, loud: number, before: number, torn: number, a: number, b: number, c: number, ring: number, wet: number): (SoundGroup, SoundGroup)
	local out = group(name, all, loud)
	tone(out, a, b, c)
	local r = Instance.new("ReverbSoundEffect")
	r.DecayTime, r.Density, r.Diffusion, r.DryLevel, r.WetLevel = ring, 1, 1, 0, wet
	r.Parent = out
	local mid = group("Torn", out, 1)
	local d = Instance.new("DistortionSoundEffect")
	d.Level = torn
	d.Parent = mid
	local inside = group("Clean", mid, 1)
	if before ~= 0 then tone(inside, before, 0, 0) end
	return inside, out
end
local function sound(id: number, g: SoundGroup, parent: Instance, from: number, to: number): Sound
	local s = Instance.new("Sound")
	s.Name, s.SoundId, s.SoundGroup, s.Volume = "Howl", "rbxassetid://" .. id, g, 0
	-- how loud he is from far away is worked out here
	s.RollOffMode = Enum.RollOffMode.Linear
	s.RollOffMinDistance, s.RollOffMaxDistance = 9000, 10000
	s.PlaybackRegionsEnabled = true
	s.PlaybackRegion = NumberRange.new(from, to)
	s.Parent = parent
	return s
end

function Howl.load(root: BasePart): { Instance }
	all = group("Still", Mix.him, 1)
	dull = tone(all, 0, 0, 0)
	local lid = Instance.new("CompressorSoundEffect")
	lid.Threshold, lid.Ratio, lid.Attack, lid.Release, lid.GainMakeup = -0.5, 50, 0.001, 0.09, 0
	lid.Parent = all
	local feet, mouth = Instance.new("Attachment"), Instance.new("Attachment")
	feet.Name, mouth.Name = "Feet", "Mouth"
	feet.Position, mouth.Position = Vector3.new(0, 0.6, 0), Vector3.new(0, 7.4, -0.6)
	feet.Parent, mouth.Parent = root, root
	local g: SoundGroup
	g, steps = chain("Steps", 0, 0, 0.4, 0, 1, 1, 0.6, -16)
	for _ = 1, 3 do table.insert(own, sound(Assets.slam, g, feet, 0, 1)) end
	for _, q in Howls.shale do table.insert(shale, sound(q[1], g, feet, q[2], q[2] + 0.5)) end
	for _, q in Howls.roof do table.insert(roof, sound(q[1], g, feet, q[2], q[2] + 0.4)) end
	for _ = 1, 3 do table.insert(deep, sound(Howls.deep[1], g, feet, Howls.deep[2], Howls.deep[2] + 1.05)) end
	local h, b
	h, voices = chain("Voice", 0, -10, 0.5, -4, 2, 8, 0.5, -18)
	b = chain("Under", 0, -10, 0.55, 0, 0, 0, 0.5, -20)
	local function voice(v: any, into: SoundGroup, twins: boolean): Voice
		local takes = {}
		for i, q in v.takes do
			takes[i] = { q = q, s = sound(q.id, into, mouth, q.from, q.to), twin = twins and sound(q.id, into, mouth, q.from, q.to) or nil, on = false }
		end
		return { takes = takes, round = v.round, at = 0, loud = 0 }
	end
	high, low = voice(Howls.high, h, true), voice(Howls.low, b, false)
	Howl.under = (b.Parent :: Instance).Parent :: SoundGroup
	local out: { Instance } = {}
	for _, l in { own, shale, roof, deep } do for _, s in l do table.insert(out, s) end end
	for _, v in { high, low } do for _, t in v.takes do table.insert(out, t.s) if t.twin then table.insert(out, t.twin) end end end
	return out
end
Howl.under = nil :: SoundGroup?

local function start(s: Sound, loud: number, long: number, speed: number, late: number)
	s:Stop()
	s.Volume, s.PlaybackSpeed = late > 0 and 0 or math.min(10, loud), speed
	ringing[s] = { s = s, loud = loud, at = -late, long = long, speed = speed }
	if late <= 0 then s:Play() end
end
-- one foot has come down.  speed: how fast he goes, studs a second
function Howl.land(speed: number)
	count += 1
	local n = count
	local run = speed > FAST
	local long = run and RUN or WALK
	local v = 0.7 * VARY[n % 6 + 1] * (run and 1.08 or 1)
	local heavy = DOWN * (0.75 + 0.25 * math.min(1, speed / 15))
	local o, s = Howls.own[n % 10 + 1], own[n % #own + 1]
	s.PlaybackRegion = NumberRange.new(o[1], o[1] + 0.4)
	start(s, o[2] * LAYER.own * heavy, math.min(long, 0.4 / v), v, 0)
	local i = (n * 3) % 8 + 1
	start(shale[i], Howls.shale[i][3] * LAYER.shale * heavy, math.min(long, 0.5 / (0.62 * v / 0.7)), 0.62 * v / 0.7, 0)
	i = (n * 5) % 6 + 1
	start(roof[i], Howls.roof[i][3] * LAYER.roof * heavy, math.min(long, 0.4 / (0.6 * v / 0.7)), 0.6 * v / 0.7, 0.02)
	start(deep[n % #deep + 1], Howls.deep[3] * LAYER.deep * heavy, math.min(long, 1), 0.95 * v / 0.7, 0)
end

local function at(list: { number }, t: number): number
	local f = math.clamp(t / Howls.hop, 0, #list - 1.001)
	local i = math.floor(f)
	return list[i + 1] + (list[i + 2] - list[i + 1]) * (f - i)
end
local function sing(v: Voice, dt: number, drive: number)
	if shout <= 0 then
		for _, t in v.takes do
			if t.on then
				t.on = false
				t.s:Stop()
				if t.twin then t.twin:Stop() end
			end
		end
		return
	end
	v.at = (v.at + dt) % v.round
	v.loud = 0
	for _, t in v.takes do
		local q = t.q
		local u = v.at - q.at
		if u < -0.5 * v.round then u += v.round elseif u > v.round - 0.5 then u -= v.round end
		if u < 0 or u > q.long then
			if t.on then
				t.on = false
				t.s:Stop()
				if t.twin then t.twin:Stop() end
			end
			continue
		end
		local speed = at(q.speed, u)
		local w = math.sin(math.clamp(u / q.fade, 0, 1) * math.pi / 2) * math.sin(math.clamp((q.long - u) / q.fade, 0, 1) * math.pi / 2)
		v.loud += w * w
		local loud = math.min(10, at(q.gain, u) * drive * w)
		t.s.PlaybackSpeed, t.s.Volume = speed, loud
		if t.twin then t.twin.PlaybackSpeed, t.twin.Volume = speed * 1.12, loud * ROUGH end
		if not t.on then
			t.on = true
			t.s:Play()
			if t.twin then t.twin:Play() end
		end
	end
end

local AROUND = { { 5, 0 }, { -5, 0 }, { 0, 5 }, { 0, -5 } }
local function between(x: number, z: number, hx: number, hz: number): number
	if Place.clear(x, z, hx, hz) then return 0 end
	local free = 0
	for _, a in AROUND do
		local px, pz = hx + a[1], hz + a[2]
		if Place.clear(hx, hz, px, pz) and Place.clear(x, z, px, pz) then free += 1 end
	end
	return free == 0 and 1 or free == 1 and 0.6 or 0.4
end
local function db(v: number): number return 10 ^ (v / 20) end
-- once a frame.  x, z: where he is.  scream: 0 not, 1 as loud as it gets.  held: he has you, and nothing is between you
function Howl.step(dt: number, ear: Vector3, x: number, z: number, scream: number, held: boolean)
	local dx, dz = x - ear.X, z - ear.Z
	local d = math.sqrt(dx * dx + dz * dz)
	local want = held and 0 or between(ear.X, ear.Z, x, z)
	wall += (want - wall) * (1 - math.exp(-dt * (want < wall and 14 or 7)))
	dull.LowGain, dull.MidGain, dull.HighGain = -3 * wall, -8 * wall, -24 * wall
	local hush = -WALL * wall ^ 1.3
	steps.Volume = STEPS * db(hush * 0.72 - math.clamp((d - 5) * 0.12, 0, 26))
	-- the scream comes up at once, and stops almost at once
	local before = shout
	shout = scream > shout and math.min(scream, shout + dt / 0.06) or math.max(scream, shout - dt / 0.22)
	if before <= 0 and shout > 0 then high.at, low.at = high.takes[count % #high.takes + 1].q.at, low.takes[count % #low.takes + 1].q.at end
	local loud = shout * db(hush - math.clamp((d - 5) * 0.1, 0, 24))
	voices.Volume = SCREAM * loud
	if Howl.under then Howl.under.Volume = SCREAM * LOW * loud end
	sing(high, dt, TEAR)
	sing(low, dt, LOWTEAR)
	for s, l in ringing do
		local was = l.at
		l.at += dt
		if was < 0 and l.at >= 0 then s:Play() end
		if l.at >= l.long then
			s:Stop()
			s.Volume = 0
			ringing[s] = nil
		elseif l.at >= 0 then
			s.Volume = math.min(10, l.loud) * math.clamp((l.long - l.at) / (l.long < 0.5 and 0.16 or 0.3), 0, 1)
		end
	end
end
-- not one sound more
function Howl.stop()
	shout = 0
	for s in ringing do s:Stop() end
	table.clear(ringing)
	for _, v in { high, low } do sing(v, 0, 0) end
end
Howl.state = function() return { shout = shout, wall = wall, high = high, low = low, ringing = ringing, count = count, steps = steps, voices = voices } end
return Howl
