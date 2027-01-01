--!strict
-- What your steps sound like, and everybody else's.  Each one is put together on the spot from a few real recordings, out of the sound library Roblox gives
-- every game (Pro Sound Effects): the thud of a shoe, and what the floor does under it.  Two that sound the same never follow each other, and the left foot
-- has its own.  When a foot comes down is up to the clock in Gait.
local SoundService = game:GetService("SoundService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Ground = require(Shared:WaitForChild("Ground"))

local Mix = require(script.Parent:WaitForChild("Mix"))
local Feet = {}
-- recording, from, to (0: as long as it is), how loud to make them all alike
local TAKES: { [string]: { { number } } } = {
	shoe = { { 9114523636, 0, 0, 0.74 }, { 9114523612, 0, 0, 0.78 }, { 9114523629, 0, 0, 1.27 }, { 9114523161, 0, 0, 0.85 }, { 9114523358, 0, 0, 1.3 }, { 9114523345, 0, 0, 1.4 }, { 9114523351, 0, 0, 1.69 } },
	pile = { { 9120063512, 0.012, 0.16, 2.68 }, { 9120063519, 0.012, 0.16, 3.65 }, { 9120063866, 0.012, 0.17, 3.54 }, { 9120063114, 0.012, 0.15, 2.3 }, { 9120062559, 0.012, 0.16, 2.95 }, { 9120063194, 0.012, 0.16, 5.27 } },
	grass = { { 9120063512, 0.012, 0.28, 4.04 }, { 9120063519, 0.012, 0.28, 4.3 }, { 9120063866, 0.012, 0.3, 4.09 }, { 9120063114, 0.012, 0.28, 3.37 }, { 9120062559, 0.012, 0.28, 4.26 }, { 9120063194, 0.012, 0.28, 5.5 } },
	hard = { { 9118247951, 0, 0.2, 0.49 }, { 9118248653, 0, 0.2, 0.42 }, { 9118248881, 0, 0.2, 0.4 }, { 9118249165, 0, 0.2, 0.42 }, { 9118249853, 0, 0.2, 0.41 }, { 9118250192, 0, 0.2, 0.41 }, { 9118250628, 0, 0.2, 0.45 }, { 9118250949, 0, 0.2, 0.44 } },
}
local BASE: { [string]: number } = { shoe = 1, pile = 0.62, grass = 0.86, hard = 1 } -- how fast they are played to begin with
-- takes: which of them.  walk, run: how loud.  v: how fast, from and to.  eq: under 400, up to 4000 and above that, in dB.  late: seconds after the heel, walking and
-- running.  toes: only when you walk
type Layer = { takes: string, walk: number, run: number, v: { number }, eq: { number }, late: { number }?, toes: boolean? }
type Floor = { loud: number, hall: number?, layers: { Layer } }
local FLOORS: { [string]: Floor } = {
	-- soft and heavy, and dry
	carpet = { loud = 1.9, layers = {
		{ takes = "shoe", walk = 0.6, run = 1, v = { 0.8, 0.94 }, eq = { -3, -1, -9 } },
		{ takes = "pile", walk = 0.34, run = 0.42, v = { 0.9, 1.1 }, eq = { -10, 0, -10 }, late = { 0.006, 0.006 } },
		{ takes = "shoe", walk = 0.2, run = 0, v = { 1, 1.15 }, eq = { -6, -3, -14 }, late = { 0.1, 0.1 }, toes = true },
	} },
	grass = { loud = 1.6, layers = {
		{ takes = "shoe", walk = 0.26, run = 0.5, v = { 0.78, 0.92 }, eq = { -3, -5, -10 } },
		{ takes = "grass", walk = 0.72, run = 1, v = { 0.88, 1.1 }, eq = { -8, 1, -4 }, late = { 0.004, 0.004 } },
		{ takes = "grass", walk = 0.34, run = 0.42, v = { 0.85, 1.05 }, eq = { -12, 0, -4 }, late = { 0.15, 0.09 } },
	} },
	concrete = { loud = 1.5, layers = {
		{ takes = "shoe", walk = 0.6, run = 1, v = { 1.1, 1.28 }, eq = { -8, 0, 8 } },
		{ takes = "hard", walk = 0.36, run = 0.66, v = { 0.8, 0.95 }, eq = { -12, 2, -8 } },
		{ takes = "shoe", walk = 0.22, run = 0, v = { 1.35, 1.5 }, eq = { -12, 0, 8 }, late = { 0.09, 0.09 }, toes = true },
	} },
	tile = { loud = 1.35, hall = -11, layers = {
		{ takes = "shoe", walk = 0.5, run = 0.85, v = { 1.25, 1.4 }, eq = { -10, 1, 9 } },
		{ takes = "hard", walk = 0.4, run = 0.7, v = { 0.95, 1.1 }, eq = { -16, 2, -4 } },
		{ takes = "shoe", walk = 0.2, run = 0, v = { 1.5, 1.65 }, eq = { -14, 0, 9 }, late = { 0.085, 0.085 }, toes = true },
	} },
}
-- the office: the same carpet, but thin and with concrete right under it
FLOORS.dry = { loud = 1.7, layers = {
	{ takes = "shoe", walk = 0.6, run = 1, v = { 0.92, 1.06 }, eq = { -5, 0, -4 } },
	{ takes = "pile", walk = 0.26, run = 0.32, v = { 0.95, 1.12 }, eq = { -12, 0, -8 }, late = { 0.006, 0.006 } },
	{ takes = "shoe", walk = 0.2, run = 0, v = { 1.1, 1.25 }, eq = { -8, -2, -8 }, late = { 0.095, 0.095 }, toes = true },
} }
FLOORS.asphalt = { loud = 1.5, layers = {
	{ takes = "shoe", walk = 0.6, run = 1, v = { 1, 1.16 }, eq = { -6, 0, 4 } },
	{ takes = "hard", walk = 0.3, run = 0.55, v = { 0.72, 0.86 }, eq = { -12, 2, -6 } },
	{ takes = "shoe", walk = 0.2, run = 0, v = { 1.2, 1.35 }, eq = { -10, 0, 4 }, late = { 0.095, 0.095 }, toes = true },
} }
-- your legs in the water: "Water Wading, Walking Through Shallow Pool".  Recording, from, to, how loud, how fast
local WADING: { [string]: { { number } } } = {
	waist = { { 9120609785, 0.10, 1.50, 0.8, 1 }, { 9120609785, 1.54, 2.60, 1.9, 1 }, { 9120609785, 2.60, 3.62, 1.4, 1 }, { 9120609785, 3.98, 5.05, 2, 1 }, { 9120609820, 0.55, 1.75, 0.95, 0.96 } },
	ankle = { { 9120609739, 0.18, 1.05, 4.6, 1.12 }, { 9120609652, 0.20, 1.45, 1.4, 1.34 }, { 9120609628, 1.05, 1.90, 1.5, 1.3 }, { 9120609785, 1.54, 2.50, 1.9, 1.5 }, { 9120609785, 3.98, 4.95, 2, 1.46 } },
}
type Voice = { s: Sound, eq: EqualizerSoundEffect?, from: number, stop: number, loud: number, v: number }
export type Shoes = { sides: { [number]: Attachment }, voices: { [string]: { Voice } }, last: { [string]: number }, queue: { any }, going: { Voice }, far: number, deep: number }
local dry: SoundGroup, hall: SoundGroup, echo: ReverbSoundEffect, pool: SoundGroup, chest: SoundGroup
local clock = 0

local function groupOf(name: string, wet: number?): SoundGroup
	local g = Instance.new("SoundGroup")
	g.Name = name
	if wet then
		local r = Instance.new("ReverbSoundEffect")
		r.DecayTime, r.Density, r.Diffusion, r.DryLevel, r.WetLevel = 2.4, 1, 1, 0, wet
		r.Parent = g
	end
	g.Parent = name == "Heart" and Mix.all or Mix.steps -- (your heart is none)
	return g
end
local function voice(id: number, from: number, to: number, parent: Instance, group: SoundGroup, far: number, tone: boolean?): Voice
	local s = Instance.new("Sound")
	s.Name = "Step"
	s.SoundId = "rbxassetid://" .. id
	s.Volume = 0
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance, s.RollOffMaxDistance = far > 0 and 7 or 60, far > 0 and far or 9000
	s.SoundGroup = group
	if to > 0 then
		-- a little more than is needed: it is faded out before the end, so no recording stops with a click
		s.PlaybackRegionsEnabled = true
		s.PlaybackRegion = NumberRange.new(from, to + 0.06)
	end
	local eq: EqualizerSoundEffect? = nil
	if tone then
		eq = Instance.new("EqualizerSoundEffect")
		eq.Parent = s
	end
	s.Parent = parent
	return { s = s, eq = eq, from = from, stop = to, loud = 0, v = 1 }
end

-- somebody's shoes.  root: the middle of them.  far: how far off you still hear them, in studs; 0 for your own
function Feet.new(root: BasePart, far: number): Shoes
	local shoes: Shoes = { sides = {}, voices = {}, last = {}, queue = {}, going = {}, far = far, deep = 1 }
	for _, side in { -1, 1 } do
		local a = Instance.new("Attachment")
		a.Name = "Shoe"
		a.Position = Vector3.new(0.7 * side, -2.9, 0)
		a.Parent = root
		shoes.sides[side] = a
	end
	return shoes
end
function Feet.drop(shoes: Shoes)
	for _, a in shoes.sides do a:Destroy() end
	table.clear(shoes.queue)
	table.clear(shoes.going)
end

local function begin(shoes: { going: { Voice } }, v: Voice, loud: number, speed: number)
	v.loud, v.v = loud, speed
	v.s.Volume = loud
	v.s.PlaybackSpeed = speed
	v.s:Play()
	if not table.find(shoes.going, v) then table.insert(shoes.going, v) end
end
local function tend(list: { Voice })
	for i = #list, 1, -1 do
		local v = list[i]
		if not v.s.IsPlaying then
			table.remove(list, i)
		elseif v.stop > 0 then
			local left = math.clamp((v.stop - v.s.TimePosition) / v.v / 0.05, 0, 1)
			v.s.Volume = v.loud * left
			if left <= 0 then v.s:Stop() end
		end
	end
end
-- any of these but the one that was last, the left foot from the one half and the right foot from the other
local function pick(shoes: Shoes, name: string, side: number): Voice
	local key = name .. side
	local list = shoes.voices[key]
	if not list then
		list = {}
		for i, t in TAKES[name] do
			if (i % 2 == 0) == (side == 1) then
				local v = voice(t[1], t[2], t[3], shoes.sides[side], dry, shoes.far, true)
				v.s:SetAttribute("Loud", t[4])
				table.insert(list, v)
			end
		end
		shoes.voices[key] = list
	end
	local k = math.random(1, #list - 1)
	if k >= (shoes.last[key] or 99) then k += 1 end
	shoes.last[key] = k
	return list[k]
end
local function between(a: number, b: number): number return a + (b - a) * math.random() end

local function play(shoes: Shoes, l: Layer, f: Floor, side: number, run: boolean, hush: number)
	local v = pick(shoes, l.takes, side)
	local eq = v.eq :: EqualizerSoundEffect
	eq.LowGain, eq.MidGain, eq.HighGain = l.eq[1], l.eq[2], l.eq[3]
	if f.hall then echo.WetLevel = f.hall end
	v.s.SoundGroup = f.hall and hall or dry
	begin(shoes, v, f.loud * (run and l.run or l.walk) * v.s:GetAttribute("Loud") :: number * 10 ^ (between(-2, 1.3) / 20) * hush, BASE[l.takes] * between(l.v[1], l.v[2]) * shoes.deep)
end
-- a foot comes down.  side: 1 right, -1 left.  hush: 1, or less to go quietly
function Feet.down(shoes: Shoes, side: number, run: boolean, x: number, z: number, hush: number?): string
	local kind = Ground.at(x, z)
	local soft = hush or 1
	if kind == "ankle" or kind == "waist" then
		local list = shoes.voices[kind]
		if not list then
			list = {}
			for _, t in WADING[kind] do
				local v = voice(t[1], t[2], t[3], shoes.sides[1], pool, shoes.far)
				v.s.Name = "Wade"
				v.s:SetAttribute("Loud", t[4])
				v.s:SetAttribute("Fast", t[5])
				table.insert(list, v)
			end
			shoes.voices[kind] = list
		end
		local k = math.random(1, #list - 1)
		if k >= (shoes.last[kind] or 99) then k += 1 end
		shoes.last[kind] = k
		local v = list[k]
		begin(shoes, v, v.s:GetAttribute("Loud") :: number * (kind == "waist" and (run and 1.35 or 0.8) or (run and 0.95 or 0.5)) * between(0.85, 1.15) * soft, v.s:GetAttribute("Fast") :: number * between(0.95, 1.05) * (run and 1.1 or 1))
		return kind
	end
	local f = FLOORS[kind] or FLOORS.carpet
	for _, l in f.layers do
		if run and l.toes then continue end
		local late = l.late and l.late[run and 2 or 1] or 0
		if late > 0.02 then
			table.insert(shoes.queue, { at = clock + late, l = l, f = f, side = side, run = run, hush = soft })
		else
			play(shoes, l, f, side, run, soft)
		end
	end
	return kind
end

-- once a frame, before anybody's step is looked at
function Feet.tick(dt: number) clock += dt end
function Feet.step(shoes: Shoes)
	for i = #shoes.queue, 1, -1 do
		local q = shoes.queue[i]
		if clock >= q.at then
			table.remove(shoes.queue, i)
			play(shoes, q.l, q.f, q.side, q.run, q.hush)
		end
	end
	tend(shoes.going)
end

-- YOUR HEART.  It pounds while he is after you and when you have run yourself empty, and it takes its time to calm down again.  Two thumps to a beat: the same
-- thud of a shoe, three times as slow and without anything above the bass.  hard: 0 to 1
local LUB, DUB = 0.31, 0.42 -- how fast they are played
local hearts: { { Voice } } = {}
local nextBeat, dubAt, dubLoud, lastBeat, which = 0, math.huge, 0, 0, 1
local function thump(loud: number, v: number)
	local k = math.random(1, #TAKES.shoe - 1)
	if k >= lastBeat then k += 1 end
	lastBeat = k
	which = which % #hearts + 1
	local h = hearts[which][k]
	h.s.Volume = 1.5 * loud * TAKES.shoe[k][4] * between(0.88, 1.05)
	h.s.PlaybackSpeed = v * between(0.97, 1.03)
	h.s:Play()
end
function Feet.heart(hard: number)
	if clock >= dubAt then
		dubAt = math.huge
		thump(dubLoud * 0.55, DUB)
	end
	if hard < 0.06 or clock < nextBeat then return end
	local loud = hard ^ 1.3
	thump(loud, LUB)
	dubAt, dubLoud = clock + 0.165 + 0.04 * (1 - hard), loud
	nextBeat = clock + 60 / (92 + 62 * hard) * between(0.98, 1.02)
end
function Feet.hush()
	for _, list in hearts do
		for _, v in list do v.s:Stop() end
	end
	dubAt = math.huge
end

function Feet.load(): { Instance }
	dry, hall, pool, chest = groupOf("Steps"), groupOf("Hall", -13), groupOf("Wading", -16), groupOf("Heart")
	echo = hall:FindFirstChildOfClass("ReverbSoundEffect") :: ReverbSoundEffect
	local need: { Instance } = {}
	for i = 1, 2 do
		hearts[i] = {}
		for k, t in TAKES.shoe do
			local v = voice(t[1], 0, 0, SoundService, chest, 0, true)
			v.s.Name = "Heart"
			local eq = v.eq :: EqualizerSoundEffect
			eq.LowGain, eq.MidGain, eq.HighGain = 0, -30, -80
			hearts[i][k] = v
		end
	end
	-- one of each, so all of them are on your device before the first step
	local seen: { [number]: boolean } = {}
	for _, lists in { TAKES, WADING } do
		for _, list in lists do
			for _, t in list do
				if not seen[t[1]] then
					seen[t[1]] = true
					table.insert(need, voice(t[1], 0, 0, SoundService, dry, 0).s)
				end
			end
		end
	end
	return need
end
Feet.FLOORS, Feet.TAKES = FLOORS, TAKES
return Feet
