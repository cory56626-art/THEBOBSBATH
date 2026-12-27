--!strict
-- Lights the lamps whose glow you could see from where you stand, fading each one in and out so nothing pops.
-- If your device can't keep up it lights fewer of them, and stops their shadows, by itself.  Some lamps flicker.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Place = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Place"))

local Lamps = { ease = 1, lit = 0 }
local BRIGHT = 0.6
local REACH, SHADOWS = { 100, 78, 58, 44 }, { 5, 3, 1, 0 }
local ALWAYS = 26 -- this close, its light can come round a corner
type Lamp = { part: BasePart, glow: SurfaceLight, bad: boolean, seed: number, x: number, z: number, d: number, want: number, now: number }
local all: { Lamp } = {}
local near: { Lamp } = {}
local turn, again = 0, 0
local WARM, OUT = Color3.fromRGB(255, 244, 214), Color3.fromRGB(120, 108, 80)

function Lamps.load(folder: Instance)
	for _, p in folder:GetChildren() do
		local g = p:FindFirstChild("Glow")
		if g and p:IsA("BasePart") then
			table.insert(all, { part = p, glow = g :: SurfaceLight, bad = p.Name == "Flicker", seed = math.random() * 100, x = p.Position.X, z = p.Position.Z, d = 0, want = 0, now = 0 })
		end
	end
	near = table.clone(all)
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

local function look(l: Lamp, x: number, z: number)
	l.d = math.sqrt((l.x - x) ^ 2 + (l.z - z) ^ 2)
	local reach = REACH[Lamps.ease]
	local v = math.clamp((reach - l.d) / 22, 0, 1)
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
		table.sort(near, function(a, b) return a.d < b.d end)
		for i, l in near do
			local s = i <= SHADOWS[Lamps.ease]
			if l.glow.Shadows ~= s then l.glow.Shadows = s end
		end
	end
	local lit = 0
	for _, l in all do
		if l.now ~= l.want then l.now = if jump then l.want elseif l.now < l.want then math.min(l.want, l.now + dt * 3) else math.max(l.want, l.now - dt * 3) end
		local on = l.now > 0
		if l.glow.Enabled ~= on then l.glow.Enabled = on end
		if on then
			lit += 1
			local v = 1
			if l.bad then
				local n = math.noise(now * 1.3, l.seed) + 0.6 * math.noise(now * 11, l.seed + 9)
				v = n > 0.42 and 0.08 or n > 0.3 and 0.55 or 1
				l.part.Color = OUT:Lerp(WARM, v)
			end
			l.glow.Brightness = BRIGHT * v * l.now
		end
	end
	Lamps.lit = lit
end
return Lamps
