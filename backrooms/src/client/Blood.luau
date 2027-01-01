--!strict
-- A little blood, and all of it little squares: it comes off as cubes, and where one lands there is a square on the carpet.  Dark, dull, and never much of it.
-- Only on your own screen; where they are comes from a number, so they are in the same places for everybody.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Place = require(Shared:WaitForChild("Place"))

local Blood = {}
Blood.COLOR = Color3.fromRGB(66, 9, 8)
Blood.DRY = Color3.fromRGB(48, 14, 11)
local DROP = 52
type Bit = { p: Part, from: Vector3, v: Vector3, lands: number, wide: number, turn: number, down: boolean? }
local THICK = 0.1 -- most of a square is under the carpet: you only see the top of it, and no two tops are less than 0.006 studs apart, or they flicker
type Lot = { bits: { Bit }, pool: { { any } }, model: Model, done: boolean }
Blood.all = {} :: { Lot }

local function square(model: Instance): Part
	local p = Instance.new("Part")
	p.Name, p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = "Blood", true, false, false, false, false
	p.Material, p.Color = Enum.Material.SmoothPlastic, Blood.COLOR
	p.Reflectance = 0
	p.Parent = model
	return p
end
-- a number of them, always the same for the same place
local function dice(x: number, z: number): (number) -> number
	local s = math.floor(x * 31 + z * 57) % 9973 + 1
	return function(k: number): number
		s = (s * 1103 + 12345) % 65521
		return s / 65521 * k
	end
end

-- at: where it comes off.  px, pz: where the neck ends up, and a few of them run together under it.  off: so far from there they begin, when your eyes are right in the middle of it (a little square in front of your nose is a big black box)
function Blood.spill(at: Vector3, px: number, pz: number, off: number?): Lot
	local model = Instance.new("Model")
	model.Name = "Blood"
	local d = dice(at.X, at.Z)
	local lot: Lot = { bits = {}, pool = {}, model = model, done = false }
	for _ = 1, 14 do
		local a, out, up = d(2 * math.pi), 2 + d(6), 1 + d(6.5)
		local v = Vector3.new(math.cos(a) * out, up, math.sin(a) * out)
		local wide = 0.09 + d(0.15)
		local from = at + Vector3.new(math.cos(a), 0, math.sin(a)) * (off or 0)
		local lands = (v.Y + math.sqrt(v.Y * v.Y + 2 * DROP * at.Y)) / DROP
		-- not through a wall
		local x, z = from.X + v.X * lands, from.Z + v.Z * lands
		if not Place.clear(at.X, at.Z, x, z, 0.2) then
			if off then continue end
			v = Vector3.new(0, v.Y, 0)
		end
		local p = square(model)
		p.Size = Vector3.one * wide
		p.Transparency = 1
		table.insert(lot.bits, { p = p, from = from, v = v, lands = lands, wide = wide, turn = d(4) })
	end
	for i = 1, 7 do
		local a, out = d(2 * math.pi), i == 1 and 0 or 0.35 + d(0.75)
		local p = square(model)
		p.Size = Vector3.new(0.05, THICK, 0.05)
		p.Transparency = 1
		-- each a hair higher than the last, or they would flicker
		table.insert(lot.pool, { p, Vector3.new(px + math.cos(a) * out, 0.006 + i * 0.006 - THICK / 2, pz + math.sin(a) * out), i == 1 and 1.5 or 0.45 + d(0.6), i * 0.16 })
	end
	model.Parent = workspace
	table.insert(Blood.all, lot)
	return lot
end
-- t: seconds since it came off.  lies: seconds since the rest of you lay still
function Blood.step(lot: Lot, t: number, lies: number)
	if lot.done then return end
	local still = true
	for k, b in lot.bits do
		local p = b.p
		if t < 0 then continue end
		p.Transparency = 0
		if t < b.lands then
			still = false
			local q = b.from + b.v * t - Vector3.new(0, 0.5 * DROP * t * t, 0)
			p.CFrame = CFrame.new(q) * CFrame.Angles(t * 9 + b.turn, t * 7, 0)
		elseif not b.down then
			b.down = true
			local q = b.from + b.v * b.lands
			p.Size = Vector3.new(b.wide * 2.8, THICK, b.wide * 2.8)
			p.CFrame = CFrame.new(q.X, 0.056 + (k % 5) * 0.006 - THICK / 2, q.Z) * CFrame.Angles(0, b.turn, 0)
		end
	end
	for _, s in lot.pool do
		local w = 1 - math.exp(-math.max(0, lies - s[4]) * 0.9)
		if w < 0.985 then still = false end
		local p = s[1] :: Part
		p.Transparency = w > 0 and 0 or 1
		p.Size = Vector3.new(s[3] * w + 0.02, THICK, s[3] * w + 0.02)
		p.CFrame = CFrame.new(s[2])
	end
	lot.done = still and t > 2
end
function Blood.wipe(lot: Lot)
	lot.model:Destroy()
	local i = table.find(Blood.all, lot)
	if i then table.remove(Blood.all, i) end
end
return Blood
