--!strict
-- Where the real surface of each character is. A running game only knows the convex hull of a body part, so a hit point
-- can float a little off a waist, an elbow or a hat brim. Skin.snap moves it onto the skin, for wounds, spurts and
-- anything else that has to sit on the body. The points come from tools/dummies/skin.py (SkinData.luau): five bytes
-- each, spread over the outside of every part. A character's points are unpacked the first time it's needed.

-- in Roblox the module next to this one; outside it (the tests), the file next to this one
local Data = require((if script then (script :: any).Parent:WaitForChild("SkinData") else "./SkinData") :: any) :: any

local Skin = {}

type Spot = { x: number, y: number, z: number, n: Vector3 } -- x, y, z: -0.5…0.5 across the part's box
local cache: { [string]: { [string]: { Spot } } } = {}

local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VALUE: { [number]: number } = {}
for i = 1, 64 do
	VALUE[ALPHABET:byte(i)] = i - 1
end

local function bytes(s: string): { number }
	local out, acc, bits = {}, 0, 0
	for i = 1, #s do
		local v = VALUE[s:byte(i)]
		if v then
			acc = acc * 64 + v
			bits += 6
			if bits >= 8 then
				bits -= 8
				local b = acc // 2 ^ bits
				table.insert(out, b)
				acc -= b * 2 ^ bits
			end
		end
	end
	return out
end

-- a direction packed into two numbers (an octahedron unfolded onto a square)
local function direction(a: number, b: number): Vector3
	local x, y = a / 255 * 2 - 1, b / 255 * 2 - 1
	local z = 1 - math.abs(x) - math.abs(y)
	if z < 0 then
		x, y = (1 - math.abs(y)) * (if x >= 0 then 1 else -1), (1 - math.abs(x)) * (if y >= 0 then 1 else -1)
	end
	return Vector3.new(x, y, z).Unit
end

-- the points of one part of one character (nil when there are none)
function Skin.spots(character: string?, part: string): { Spot }?
	if not character then
		return nil
	end
	local c = cache[character]
	if not c then
		c = {}
		cache[character] = c
		for name, packed in Data[character] or {} do
			local list, b = {}, bytes(packed)
			for i = 1, #b, 5 do
				table.insert(list, { x = b[i] / 255 - 0.5, y = b[i + 1] / 255 - 0.5, z = b[i + 2] / 255 - 0.5, n = direction(b[i + 3], b[i + 4]) })
			end
			c[name] = list
		end
	end
	return c[part]
end

-- The spot on the skin that belongs to `at` (a point on or near the part, in the part's own space), and which way the
-- skin faces there. With `dir` (the way a bullet or blade was going, also in the part's space) it follows that line in,
-- so a hole appears where the shot was aimed. `size` is the part's size.
function Skin.snap(character: string?, part: string, size: Vector3, at: Vector3, dir: Vector3?): (Vector3, Vector3)
	local list = Skin.spots(character, part)
	if not list or #list == 0 then
		-- no points for it: the nearest face of the box
		local u = Vector3.new(at.X / size.X, at.Y / size.Y, at.Z / size.Z)
		local ax, ay, az = math.abs(u.X), math.abs(u.Y), math.abs(u.Z)
		local n = if ax >= ay and ax >= az then Vector3.new(math.sign(u.X), 0, 0)
			elseif ay >= az then Vector3.new(0, math.sign(u.Y), 0)
			else Vector3.new(0, 0, if u.Z >= 0 then 1 else -1)
		return at, n
	end
	local sx, sy, sz = size.X, size.Y, size.Z
	local d = if dir and dir.Magnitude > 0.01 then dir.Unit else nil
	-- the three closest points: along the line when there is one (a point behind the surface costs a little), else in space
	local b1, b2, b3 = math.huge, math.huge, math.huge
	local s1: Spot, s2: Spot, s3: Spot = list[1], list[1], list[1]
	for _, s in list do
		local ox, oy, oz = s.x * sx - at.X, s.y * sy - at.Y, s.z * sz - at.Z
		local e = ox * ox + oy * oy + oz * oz
		if d then
			local along = ox * d.X + oy * d.Y + oz * d.Z
			e = e - along * along * 0.8
			if s.n:Dot(d) > -0.05 then
				e += 0.12 -- it faces away from where the hit came from
			end
		end
		if e < b1 then
			b3, s3, b2, s2, b1, s1 = b2, s2, b1, s1, e, s
		elseif e < b2 then
			b3, s3, b2, s2 = b2, s2, e, s
		elseif e < b3 then
			b3, s3 = e, s
		end
	end
	local w1, w2, w3 = 1 / (b1 + 2e-4), 1 / (b2 + 2e-4), 1 / (b3 + 2e-4)
	if s2.n:Dot(s1.n) < 0.3 then
		w2 = 0 -- round a corner: not the same bit of skin
	end
	if s3.n:Dot(s1.n) < 0.3 then
		w3 = 0
	end
	local sum = w1 + w2 + w3
	local n = (s1.n * w1 + s2.n * w2 + s3.n * w3).Unit
	local p = Vector3.new((s1.x * w1 + s2.x * w2 + s3.x * w3) / sum * sx, (s1.y * w1 + s2.y * w2 + s3.y * w3) / sum * sy,
		(s1.z * w1 + s2.z * w2 + s3.z * w3) / sum * sz)
	-- onto the flat piece of skin around those points: along the shot, or straight down
	local off = (p - at):Dot(n)
	local spot = at + n * off
	if d and d:Dot(n) < -0.35 then
		local along = off / d:Dot(n)
		if math.abs(along) < 0.8 then
			spot = at + d * along
		end
	end
	-- never far from the points it came from
	local slip = spot - p
	if slip.Magnitude > 0.22 then
		spot = p + slip.Unit * 0.22
	end
	-- nor off the part
	local hx, hy, hz = sx / 2, sy / 2, sz / 2
	spot = Vector3.new(math.clamp(spot.X, -hx, hx), math.clamp(spot.Y, -hy, hy), math.clamp(spot.Z, -hz, hz))
	return spot, n
end

-- a point on the outside of a part (0…1 picks which), for something to stick to
function Skin.pick(character: string?, part: string, size: Vector3, r: number): (Vector3, Vector3)
	local list = Skin.spots(character, part)
	if not list or #list == 0 then
		return Vector3.new(0, 0, -size.Z / 2), Vector3.new(0, 0, -1)
	end
	local s = list[1 + math.floor(math.clamp(r, 0, 0.9999) * #list)]
	return Vector3.new(s.x * size.X, s.y * size.Y, s.z * size.Z), s.n
end

return Skin
