--!strict
-- Lights the lamps whose glow you could see from where you stand, fading each one in and out so nothing pops.
-- If your device can't keep up it lights fewer of them, and stops their shadows, by itself.  Some lamps flicker.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Place = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Place"))
local Power = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Power"))
local Doors = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Doors"))
local Office = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Office"))

local Lamps = { ease = 1, lit = 0, turned = 1 } -- turned: up or down, from the owner's test menu
-- what a device that can't keep up gives away first is shadows, and only then how far the lamps go
local REACH, SHADOWS = { 100, 94, 84, 62 }, { 9, 5, 2, 0 }
local ACROSS = 3 -- lamps with a Far like this are lit however far off they are, on every device: in the office you have to see what stands at the other end
local MOST = 38 -- lit at once.  On a wide open floor the furthest ones give way
local ALWAYS = 26 -- this close, its light can come round a corner
type Lamp = { part: BasePart, costs: number, first: number, glow: SurfaceLight, bad: boolean, seed: number, x: number, z: number, d: number, want: number, now: number, fresh: boolean, bright: number, far: number, lens: ImageLabel?, halo: ImageLabel?, piece: number, own: number, power: number, color: Color3, shown: number, door: number?, ajar: number, window: number?, battery: boolean }
local all: { Lamp } = {}
local near: { Lamp } = {}
local turn, again = 0, 0
local DARK = Color3.new(0.24, 0.23, 0.2)
local NIGHT = Color3.new(0.022, 0.021, 0.019) -- the lamp itself while there is no electricity

-- lamps come and go with the walls around you (Halls)
function Lamps.add(p: BasePart)
	local g = p:FindFirstChild("Glow")
	if not g then return end
	local at = p:GetAttribute("At") or p.Position
	-- a lamp high up in a hall can be seen from further away (Far)
	local face = p:FindFirstChild("Face", true)
	local l: Lamp = { lens = face and face:FindFirstChild("Lens") :: ImageLabel?, halo = face and face:FindFirstChild("Glow") :: ImageLabel?, bright = (g :: SurfaceLight).Brightness, far = p:GetAttribute("Far") or 1, part = p, glow = g :: SurfaceLight, bad = p.Name == "Flicker", costs = p:GetAttribute("Soft") and 0 or g:IsA("PointLight") and 3 or 1, first = g:IsA("SpotLight") and 0.4 or 1, seed = math.random() * 100, x = at.X, z = at.Z, d = math.huge, want = 0, now = 0, fresh = true, piece = Power.at(at.X, at.Z), own = math.random(), power = 1, color = p.Color, shown = 1, door = p:GetAttribute("Door") :: number?, ajar = 1, window = p:GetAttribute("Window") :: number?, battery = p:GetAttribute("Battery") == true }
	table.insert(all, l)
	table.insert(near, l)
end
function Lamps.remove(p: BasePart)
	for _, list in { all, near } do
		for i, l in list do
			if l.part == p then table.remove(list, i) break end
		end
	end
end

-- how bright the lamp itself looks: 1 on, 0 no electricity
local function show(l: Lamp, v: number)
	if math.abs(v - l.shown) < 0.01 then return end
	l.shown = v
	if l.part.Transparency < 1 then l.part.Color = NIGHT:Lerp(l.color, v) end
	if l.lens and l.halo then
		l.lens.ImageColor3 = v < 0.02 and NIGHT or DARK:Lerp(Color3.new(1, 1, 1), v)
		l.halo.ImageTransparency = 1 - v
	end
end

-- can you see the lamp, or any of the floor and walls it lights?
local function seen(l: Lamp, x: number, z: number): boolean
	if Place.clear(x, z, l.x, l.z) then return true end
	for k = 0, 5 do
		local a = k * math.pi / 3
		if Place.clear(x, z, l.x + 7 * math.cos(a), l.z + 7 * math.sin(a)) then return true end
	end
	return false
end

local close = 1000 -- how far the lamps are allowed to go on
local function look(l: Lamp, x: number, z: number)
	l.d = math.sqrt((l.x - x) ^ 2 + (l.z - z) ^ 2)
	local reach, edge = REACH[Lamps.ease] * l.far, close
	if l.far >= ACROSS then reach, edge = 1e4, 1e4 end
	local v = math.clamp((reach - l.d) / 22, 0, 1)
	v = math.min(v, math.clamp((edge - l.d) / 14, 0, 1))
	l.want = if v > 0 and (l.d < ALWAYS or seen(l, x, z)) then v else 0
end

function Lamps.step(now: number, dt: number, eye: Vector3, jump: boolean?)
	if #all == 0 then return end
	-- a few are looked at each frame, so all of them come round six times a second or so
	for _ = 1, if jump then #all else math.ceil(#all * math.min(dt * 6, 1)) do
		turn = turn % #all + 1
		look(all[turn], eye.X, eye.Z)
	end
	if now > again then
		again = now + 0.3
		table.sort(near, function(a, b) return a.d * a.first < b.d * b.first end)
		-- one that shines all round has to look for shadows on all sides, so it counts for three
		local left = SHADOWS[Lamps.ease]
		for _, l in near do
			local s = l.costs > 0 and left >= l.costs
			if s then left -= l.costs elseif l.costs > 0 then left = math.min(left, 2) end
			if l.glow.Shadows ~= s then l.glow.Shadows = s end
		end
	end
	local lit = 0
	for _, l in all do
		if l.fresh then
			-- it has only just been put up: if you can see it, it was always on
			l.fresh = false
			look(l, eye.X, eye.Z)
			l.now = l.want
		end
		if l.now ~= l.want then l.now = if jump then l.want elseif l.now < l.want then math.min(l.want, l.now + dt * 3) else math.max(l.want, l.now - dt * 3) end
		l.power = l.battery and 1 or Power.glow(l.piece, l.own, now)
		-- its light comes through a door
		if l.door then l.ajar += ((math.abs((Doors.get(l.door) :: any).state) ~= Doors.SHUT and 1 or 0) - l.ajar) * (1 - math.exp(-dt * 9)) l.power *= l.ajar end
		local v = l.power
		-- outside the office something goes by.  At the same moment for everybody
		if l.window and l.now > 0 then v *= 1 - Office.shade(l.window >= 0, l.window >= 0 and l.window or -1 - l.window, workspace:GetServerTimeNow()) end
		if l.bad and v > 0 and l.now > 0 then
			local n = math.noise(now * 1.3, l.seed) + 0.6 * math.noise(now * 11, l.seed + 9)
			v *= n > 0.42 and 0.08 or n > 0.3 and 0.55 or 1
		end
		show(l, v)
		local on = l.now > 0 and v > 0
		if l.glow.Enabled ~= on then l.glow.Enabled = on end
		if on then
			lit += 1
			l.glow.Brightness = l.bright * v * l.now * Lamps.turned
		end
	end
	Lamps.lit = lit
	-- too many at once: the edge comes in; plenty to spare: it goes out again
	if lit > MOST then close = math.max(40, math.min(close, REACH[Lamps.ease]) - dt * 30) elseif lit < MOST - 6 then close = math.min(1000, close + dt * 8) end
end

-- too much for this device?  Then a step further down (ease), and up again once it has run well for a while: recording your screen makes it slow, and that ends.
-- Every time it turns out to be too early the next try takes longer, so the lamps never go back and forth
local SLOW, FINE = 48, 56 -- frames a second
local busy, beats, tired, calm, trial, since = 0, 0, 0, 0, 30, math.huge
function Lamps.beat(dt: number)
	busy += dt
	beats += 1
	since += dt
	if busy < 3 then return end
	local rate = beats / busy
	busy, beats = 0, 0
	if rate < SLOW then
		tired += 1
		calm = 0
		if tired >= 2 and Lamps.ease < #REACH then
			if since < 40 then trial = math.min(trial * 2, 600) end
			Lamps.ease, tired = Lamps.ease + 1, 0
		end
	else
		tired = 0
		calm = rate >= FINE and calm + 3 or 0
		if calm >= trial and Lamps.ease > 1 then Lamps.ease, calm, since = Lamps.ease - 1, 0, 0 end
	end
end
return Lamps
