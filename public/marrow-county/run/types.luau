-- The values the game is made of, on their own, with no engine under them: places, turns, colours, sizes on a screen,
-- names of things. A Vector3 is Luau's own vector (whoever loads this gives vectors `vectorMeta` as their metatable).
-- What each of them answers follows Lune's @lune/roblox, which is what the game's own tests run on.
local T = {}
local V3new = vector.create
local mag, vdot, vcross, vnorm = vector.magnitude, vector.dot, vector.cross, vector.normalize
local floor, sqrt, sin, cos, atan2, asin, acos, abs, min, max, clamp, pi = math.floor, math.sqrt, math.sin, math.cos, math.atan2, math.asin, math.acos, math.abs, math.min, math.max, math.clamp, math.pi
local kind = {} :: { [any]: string } -- by metatable
T.kind = kind
local rawtype, getmt = type, getmetatable

local function typeof_(x)
	local t = rawtype(x)
	if t == "table" then
		local m = getmt(x)
		if m then
			local k = kind[m]
			if k then return k end
			k = rawtype(m) == "table" and rawget(m, "__kind")
			if k then return k end
		end
		return "table"
	elseif t == "vector" then
		return "Vector3"
	end
	return t
end
T.typeof = typeof_

-- (tostring, and numbers as everything here keeps them: in single precision)
local cell = buffer.create(4)
local wf, rf = buffer.writef32, buffer.readf32
local function f32(x) wf(cell, 0, x) return rf(cell, 0) end
local function int(x) x = x or 0 return if x >= 0 then floor(x) else -floor(-x) end -- toward nothing, as a cast does

-- Vector3 --------------------------------------------------------------------------------------------------------------------
local Vector3 = { zero = V3new(0, 0, 0), one = V3new(1, 1, 1), xAxis = V3new(1, 0, 0), yAxis = V3new(0, 1, 0), zAxis = V3new(0, 0, 1) }
function Vector3.new(x, y, z) return V3new(x or 0, y or 0, z or 0) end
T.Vector3 = Vector3
local V = {}
function V.Dot(a, b) return vdot(a, b) end
function V.Cross(a, b) return vcross(a, b) end
function V.Lerp(a, b, k) return a + (b - a) * k end
function V.FuzzyEq(a, b, e) e = e or 1e-5 return abs(a.X - b.X) <= e and abs(a.Y - b.Y) <= e and abs(a.Z - b.Z) <= e end
function V.Angle(a, b, axis)
	local s = atan2(mag(vcross(a, b)), vdot(a, b))
	if axis and vdot(vcross(a, b), axis) < 0 then return -s end
	return s
end
function V.Abs(a) return vector.abs(a) end
function V.Floor(a) return vector.floor(a) end
function V.Ceil(a) return vector.ceil(a) end
function V.Sign(a) return vector.sign(a) end
function V.Max(a, b, ...) return vector.max(a, b, ...) end
function V.Min(a, b, ...) return vector.min(a, b, ...) end
T.vectorMeta = {
	__index = function(v, k)
		if k == "Magnitude" then return mag(v) elseif k == "Unit" then return v / mag(v) end
		local m = V[k]
		if m then return m end
		if k == "x" or k == "y" or k == "z" then return nil end
		error(tostring(k) .. " is not a valid member of Vector3", 2)
	end,
	__tostring = function(v) return `{v.X}, {v.Y}, {v.Z}` end,
}

-- Vector2 --------------------------------------------------------------------------------------------------------------------
local Vector2 = {}
local V2 = { __kind = "Vector2" }
kind[V2] = "Vector2"
local function v2(x, y) return setmetatable({ X = x, Y = y }, V2) end
function Vector2.new(x, y) return v2(f32(x or 0), f32(y or 0)) end
Vector2.zero, Vector2.one, Vector2.xAxis, Vector2.yAxis = v2(0, 0), v2(1, 1), v2(1, 0), v2(0, 1)
local V2m = {}
function V2m.Dot(a, b) return a.X * b.X + a.Y * b.Y end
function V2m.Cross(a, b) return a.X * b.Y - a.Y * b.X end
function V2m.Lerp(a, b, k) return v2(a.X + (b.X - a.X) * k, a.Y + (b.Y - a.Y) * k) end
function V2m.Abs(a) return v2(abs(a.X), abs(a.Y)) end
function V2m.Floor(a) return v2(floor(a.X), floor(a.Y)) end
function V2m.Ceil(a) return v2(math.ceil(a.X), math.ceil(a.Y)) end
function V2m.Sign(a) return v2(math.sign(a.X), math.sign(a.Y)) end
function V2m.Max(a, b) return v2(max(a.X, b.X), max(a.Y, b.Y)) end
function V2m.Min(a, b) return v2(min(a.X, b.X), min(a.Y, b.Y)) end
function V2m.FuzzyEq(a, b, e) e = e or 1e-5 return abs(a.X - b.X) <= e and abs(a.Y - b.Y) <= e end
function V2m.Angle(a, b) return atan2(abs(V2m.Cross(a, b)), V2m.Dot(a, b)) end
V2.__index = function(a, k)
	if k == "Magnitude" then return sqrt(a.X * a.X + a.Y * a.Y)
	elseif k == "Unit" then local m = sqrt(a.X * a.X + a.Y * a.Y) return v2(a.X / m, a.Y / m) end
	local m = V2m[k]
	if m then return m end
	error(tostring(k) .. " is not a valid member of Vector2", 2)
end
V2.__newindex = function() error("Vector2 can't be changed", 2) end
V2.__add = function(a, b) return v2(a.X + b.X, a.Y + b.Y) end
V2.__sub = function(a, b) return v2(a.X - b.X, a.Y - b.Y) end
V2.__mul = function(a, b)
	if rawtype(a) == "number" then return v2(a * b.X, a * b.Y) elseif rawtype(b) == "number" then return v2(a.X * b, a.Y * b) end
	return v2(a.X * b.X, a.Y * b.Y)
end
V2.__div = function(a, b)
	if rawtype(a) == "number" then return v2(a / b.X, a / b.Y) elseif rawtype(b) == "number" then return v2(a.X / b, a.Y / b) end
	return v2(a.X / b.X, a.Y / b.Y)
end
V2.__unm = function(a) return v2(-a.X, -a.Y) end
V2.__eq = function(a, b) return a.X == b.X and a.Y == b.Y end
V2.__tostring = function(a) return `{a.X}, {a.Y}` end
T.Vector2 = Vector2

-- CFrame: where, and which way its right, its up and its back point ---------------------------------------------------------
local CFrame = {}
local C = { __kind = "CFrame" }
kind[C] = "CFrame"
local XA, YA, ZA, ZERO = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis, Vector3.zero
local setmt = setmetatable
local function mk(p, r, u, b) return setmt({ Position = p, XVector = r, YVector = u, ZVector = b }, C) end
T.mk = mk
local function look(at, way, up)
	-- (a camera's own way round: it looks along its own -Z)
	local back = -(way / mag(way))
	up = up or YA
	local right = vcross(up, back)
	local m = mag(right)
	if m < 1e-5 then
		-- straight up, or straight down
		if back.Y < 0 then return mk(at, V3new(0, 0, -1), V3new(1, 0, 0), V3new(0, -1, 0)) end
		if back.Y > 0 then return mk(at, V3new(0, 0, 1), V3new(1, 0, 0), V3new(0, 1, 0)) end
		return mk(at, right / m, vcross(back, right / m), back)
	end
	right /= m
	return mk(at, right, vcross(back, right), back)
end
local function quat(p, x, y, z, w)
	return mk(p,
		V3new(1 - 2 * (y * y + z * z), 2 * (x * y + z * w), 2 * (x * z - y * w)),
		V3new(2 * (x * y - z * w), 1 - 2 * (x * x + z * z), 2 * (y * z + x * w)),
		V3new(2 * (x * z + y * w), 2 * (y * z - x * w), 1 - 2 * (x * x + y * y)))
end
function CFrame.new(a, b, c, d, e, f, g, h, i, j, k, l)
	if a == nil then return mk(ZERO, XA, YA, ZA)
	elseif rawtype(a) == "vector" then
		if b then return look(a, b - a) end
		return mk(a, XA, YA, ZA)
	elseif rawtype(a) ~= "number" or rawtype(b) ~= "number" or rawtype(c) ~= "number" then
		error("Invalid arguments to constructor", 2)
	elseif d == nil then return mk(V3new(a, b, c), XA, YA, ZA)
	elseif h == nil then return quat(V3new(a, b, c), d, e, f, g)
	end
	return mk(V3new(a, b, c), V3new(d, g, j), V3new(e, h, k), V3new(f, i, l))
end
CFrame.identity = mk(ZERO, XA, YA, ZA)
function CFrame.lookAt(from, to, up) return look(from, to - from, up) end
function CFrame.lookAlong(from, way, up) return look(from, way, up) end
function CFrame.fromMatrix(p, r, u, b) return mk(p, r, u, b or (function() local x = vcross(r, u) return x / mag(x) end)()) end
-- turned about its own x, then y, then z
local function xyz(a, b, c)
	local ca, sa, cb, sb, cc, sc = cos(a), sin(a), cos(b), sin(b), cos(c), sin(c)
	return mk(ZERO, V3new(cb * cc, ca * sc + sa * sb * cc, sa * sc - ca * sb * cc), V3new(-cb * sc, ca * cc - sa * sb * sc, sa * cc + ca * sb * sc), V3new(sb, -sa * cb, ca * cb))
end
local function yxz(a, b, c)
	local ca, sa, cb, sb, cc, sc = cos(a), sin(a), cos(b), sin(b), cos(c), sin(c)
	return mk(ZERO, V3new(cb * cc + sb * sa * sc, ca * sc, cb * sa * sc - sb * cc), V3new(sb * sa * cc - cb * sc, ca * cc, sb * sc + cb * sa * cc), V3new(sb * ca, -sa, cb * ca))
end
CFrame.Angles, CFrame.fromEulerAnglesXYZ = xyz, xyz
CFrame.fromOrientation, CFrame.fromEulerAnglesYXZ = yxz, yxz
function CFrame.fromEulerAngles(a, b, c, order)
	local n = if order then order.Name else "XYZ"
	if n == "XYZ" then return xyz(a, b, c) elseif n == "YXZ" then return yxz(a, b, c) end
	local m = { X = xyz(a, 0, 0), Y = xyz(0, b, 0), Z = xyz(0, 0, c) }
	return m[string.sub(n, 1, 1)] * m[string.sub(n, 2, 2)] * m[string.sub(n, 3, 3)]
end
function CFrame.fromAxisAngle(axis, t)
	local a = axis / mag(axis)
	local s = sin(t / 2)
	return quat(ZERO, a.X * s, a.Y * s, a.Z * s, cos(t / 2))
end
function CFrame.fromRotationBetweenVectors(a, b)
	a, b = a / mag(a), b / mag(b)
	local d = vdot(a, b)
	if d > 1 - 1e-6 then return CFrame.identity end
	if d < -1 + 1e-6 then
		local n = if abs(a.X) < 0.9 then vcross(a, XA) else vcross(a, YA)
		return CFrame.fromAxisAngle(n, pi)
	end
	local c = vcross(a, b)
	local w = 1 + d
	local l = sqrt(vdot(c, c) + w * w)
	return quat(ZERO, c.X / l, c.Y / l, c.Z / l, w / l)
end
T.CFrame = CFrame
local M = {}
local function turn(a, v) return a.XVector * v.X + a.YVector * v.Y + a.ZVector * v.Z end
local function back(a, v) return V3new(vdot(a.XVector, v), vdot(a.YVector, v), vdot(a.ZVector, v)) end
C.__mul = function(a, b)
	if rawtype(b) == "vector" then
		return a.Position + a.XVector * b.X + a.YVector * b.Y + a.ZVector * b.Z
	end
	local r, u, l = a.XVector, a.YVector, a.ZVector
	local p, x, y, z = b.Position, b.XVector, b.YVector, b.ZVector
	return setmt({
		Position = a.Position + r * p.X + u * p.Y + l * p.Z,
		XVector = r * x.X + u * x.Y + l * x.Z,
		YVector = r * y.X + u * y.Y + l * y.Z,
		ZVector = r * z.X + u * z.Y + l * z.Z,
	}, C)
end
C.__add = function(a, v) return mk(a.Position + v, a.XVector, a.YVector, a.ZVector) end
C.__sub = function(a, v) return mk(a.Position - v, a.XVector, a.YVector, a.ZVector) end
C.__eq = function(a, b) return a.Position == b.Position and a.XVector == b.XVector and a.YVector == b.YVector and a.ZVector == b.ZVector end
C.__newindex = function() error("CFrame can't be changed", 2) end
function M.Inverse(a)
	local r, u, l, p = a.XVector, a.YVector, a.ZVector, a.Position
	-- the real thing works out a proper inverse, which only matters to something that's been stretched
	local det = vdot(r, vcross(u, l))
	if abs(det - 1) > 1e-3 then
		local cx, cy, cz = vcross(u, l) / det, vcross(l, r) / det, vcross(r, u) / det
		return mk(-V3new(vdot(cx, p), vdot(cy, p), vdot(cz, p)), V3new(cx.X, cy.X, cz.X), V3new(cx.Y, cy.Y, cz.Y), V3new(cx.Z, cy.Z, cz.Z))
	end
	return mk(V3new(-vdot(r, p), -vdot(u, p), -vdot(l, p)), V3new(r.X, u.X, l.X), V3new(r.Y, u.Y, l.Y), V3new(r.Z, u.Z, l.Z))
end
local inverse = M.Inverse
function M.GetComponents(a)
	local p, r, u, l = a.Position, a.XVector, a.YVector, a.ZVector
	return p.X, p.Y, p.Z, r.X, u.X, l.X, r.Y, u.Y, l.Y, r.Z, u.Z, l.Z
end
function M.PointToWorldSpace(a, v) return a.Position + turn(a, v) end
function M.PointToObjectSpace(a, v) return back(a, v - a.Position) end
function M.VectorToWorldSpace(a, v) return turn(a, v) end
function M.VectorToObjectSpace(a, v) return back(a, v) end
function M.ToWorldSpace(a, b) return a * b end
function M.ToObjectSpace(a, b) return inverse(a) * b end
function M.ToOrientation(a)
	local r, u, l = a.XVector, a.YVector, a.ZVector
	return asin(clamp(-l.Y, -1, 1)), atan2(l.X, l.Z), atan2(r.Y, u.Y)
end
M.ToEulerAnglesYXZ = M.ToOrientation
function M.ToEulerAnglesXYZ(a)
	local l = a.ZVector
	return atan2(-l.Y, l.Z), asin(clamp(l.X, -1, 1)), atan2(-a.YVector.X, a.XVector.X)
end
M.ToEulerAngles = M.ToEulerAnglesXYZ
local function toQuat(a)
	local r, u, l = a.XVector, a.YVector, a.ZVector
	local m00, m11, m22 = r.X, u.Y, l.Z
	if m22 <= 0 then
		local d, o = m11 - m00, 1 - m22
		if d <= 0 then
			local f = o - d
			local k = 0.5 / sqrt(f)
			return f * k, (r.Y + u.X) * k, (r.Z + l.X) * k, (u.Z - l.Y) * k
		end
		local f = o + d
		local k = 0.5 / sqrt(f)
		return (r.Y + u.X) * k, f * k, (u.Z + l.Y) * k, (l.X - r.Z) * k
	end
	local s, o = m11 + m00, 1 + m22
	if s <= 0 then
		local f = o - s
		local k = 0.5 / sqrt(f)
		return (r.Z + l.X) * k, (u.Z + l.Y) * k, f * k, (r.Y - u.X) * k
	end
	local f = o + s
	local k = 0.5 / sqrt(f)
	return (u.Z - l.Y) * k, (l.X - r.Z) * k, (r.Y - u.X) * k, f * k
end
function M.ToAxisAngle(a)
	local x, y, z, w = toQuat(a)
	local s = sqrt(x * x + y * y + z * z)
	if s < 1e-8 then return XA, 0 end
	local t = 2 * atan2(s, abs(w))
	local k = if w < 0 then -1 / s else 1 / s
	return V3new(x * k, y * k, z * k), t
end
function M.Lerp(a, b, k)
	if k == 0 then return a end
	local ax, ay, az, aw = toQuat(a)
	local bx, by, bz, bw = toQuat(b)
	local d = ax * bx + ay * by + az * bz + aw * bw
	if d < 0 then bx, by, bz, bw, d = -bx, -by, -bz, -bw, -d end
	local p, q
	if d > 0.9995 then
		p, q = 1 - k, k
	else
		local t = acos(d)
		local s = 1 / sin(t)
		p, q = sin((1 - k) * t) * s, sin(k * t) * s
	end
	local x, y, z, w = ax * p + bx * q, ay * p + by * q, az * p + bz * q, aw * p + bw * q
	local n = 1 / sqrt(x * x + y * y + z * z + w * w)
	local pa = a.Position
	return quat(pa + (b.Position - pa) * k, x * n, y * n, z * n, w * n)
end
function M.Orthonormalize(a)
	local r, u = a.XVector, a.YVector
	r /= mag(r)
	u -= r * vdot(r, u)
	u /= mag(u)
	return mk(a.Position, r, u, vcross(r, u))
end
function M.FuzzyEq(a, b, e) return V.FuzzyEq(a.Position, b.Position, e) and V.FuzzyEq(a.XVector, b.XVector, e) and V.FuzzyEq(a.YVector, b.YVector, e) and V.FuzzyEq(a.ZVector, b.ZVector, e) end
M.components = nil
C.__index = function(a, k)
	local m = M[k]
	if m then return m end
	if k == "LookVector" then return -a.ZVector
	elseif k == "RightVector" then return a.XVector
	elseif k == "UpVector" then return a.YVector
	elseif k == "X" then return a.Position.X
	elseif k == "Y" then return a.Position.Y
	elseif k == "Z" then return a.Position.Z
	elseif k == "Rotation" then return mk(ZERO, a.XVector, a.YVector, a.ZVector)
	end
	error(tostring(k) .. " is not a valid member of CFrame", 2)
end
C.__tostring = function(a) return table.concat({ M.GetComponents(a) }, ", ") end

-- Colours --------------------------------------------------------------------------------------------------------------------
local Color3 = {}
local K = { __kind = "Color3" }
kind[K] = "Color3"
local function color(r, g, b) return setmt({ R = r, G = g, B = b }, K) end
function Color3.new(r, g, b) return color(f32(r or 0), f32(g or 0), f32(b or 0)) end
function Color3.fromRGB(r, g, b) return color(f32((r or 0) / 255), f32((g or 0) / 255), f32((b or 0) / 255)) end
function Color3.fromHSV(h, s, v)
	local i = floor(h * 6)
	local f = h * 6 - i
	local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
	i %= 6
	if i == 0 then return Color3.new(v, t, p) elseif i == 1 then return Color3.new(q, v, p) elseif i == 2 then return Color3.new(p, v, t) elseif i == 3 then return Color3.new(p, q, v) elseif i == 4 then return Color3.new(t, p, v) end
	return Color3.new(v, p, q)
end
function Color3.fromHex(h)
	h = string.gsub(h, "#", "")
	if #h == 3 then h = string.gsub(h, ".", "%0%0") end
	return Color3.fromRGB(tonumber(string.sub(h, 1, 2), 16), tonumber(string.sub(h, 3, 4), 16), tonumber(string.sub(h, 5, 6), 16))
end
T.Color3 = Color3
local Km = {}
function Km.Lerp(a, b, k) return color(a.R + (b.R - a.R) * k, a.G + (b.G - a.G) * k, a.B + (b.B - a.B) * k) end
function Km.ToHSV(a)
	local r, g, b = a.R, a.G, a.B
	local hi, lo = max(r, g, b), min(r, g, b)
	local d = hi - lo
	local h = 0
	if d > 0 then
		if hi == r then h = ((g - b) / d) % 6 elseif hi == g then h = (b - r) / d + 2 else h = (r - g) / d + 4 end
	end
	return h / 6, if hi > 0 then d / hi else 0, hi
end
function Km.ToHex(a) return string.format("%02x%02x%02x", clamp(math.round(a.R * 255), 0, 255), clamp(math.round(a.G * 255), 0, 255), clamp(math.round(a.B * 255), 0, 255)) end
K.__index = function(_, k)
	local m = Km[k]
	if m then return m end
	error(tostring(k) .. " is not a valid member of Color3", 2)
end
K.__newindex = function() error("Color3 can't be changed", 2) end
K.__add = function(a, b) return color(a.R + b.R, a.G + b.G, a.B + b.B) end
K.__sub = function(a, b) return color(a.R - b.R, a.G - b.G, a.B - b.B) end
K.__mul = function(a, b) if rawtype(a) == "number" then a, b = b, a end if rawtype(b) == "number" then return color(a.R * b, a.G * b, a.B * b) end return color(a.R * b.R, a.G * b.G, a.B * b.B) end
K.__div = function(a, b) if rawtype(b) == "number" then return color(a.R / b, a.G / b, a.B / b) end return color(a.R / b.R, a.G / b.G, a.B / b.B) end
K.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
K.__tostring = function(a) return `{a.R}, {a.G}, {a.B}` end

-- the small ones: a list of names, and how to write one down ----------------------------------------------------------------
local function plain(name, fields, more)
	local mt = { __kind = name }
	kind[mt] = name
	more = more or {}
	mt.__index = function(a, k)
		local m = more[k]
		if m ~= nil then return m end
		local g = more["get" .. tostring(k)]
		if g then return g(a) end
		error(tostring(k) .. " is not a valid member of " .. name, 2)
	end
	mt.__newindex = function() error(name .. " can't be changed", 2) end
	mt.__eq = function(a, b) for _, f in fields do if a[f] ~= b[f] then return false end end return true end
	mt.__tostring = function(a) local t = {} for i, f in fields do t[i] = tostring(a[f]) end return table.concat(t, ", ") end
	return mt
end
local UDim_ = plain("UDim", { "Scale", "Offset" })
local function ud(s, o) return setmt({ Scale = s, Offset = o }, UDim_) end
T.UDim = { new = function(s, o) return ud(f32(s or 0), int(o)) end }
UDim_.__add = function(a, b) return ud(a.Scale + b.Scale, a.Offset + b.Offset) end
UDim_.__sub = function(a, b) return ud(a.Scale - b.Scale, a.Offset - b.Offset) end
UDim_.__unm = function(a) return ud(-a.Scale, -a.Offset) end
local UDim2m = { getWidth = function(a) return a.X end, getHeight = function(a) return a.Y end }
local UDim2_ = plain("UDim2", { "X", "Y" }, UDim2m)
local function ud2(x, y) return setmt({ X = x, Y = y }, UDim2_) end
T.UDim2 = {
	new = function(a, b, c, d)
		if a == nil then return ud2(ud(0, 0), ud(0, 0)) end
		if rawtype(a) == "table" then return ud2(a, b or ud(0, 0)) end
		return ud2(ud(f32(a), int(b)), ud(f32(c or 0), int(d)))
	end,
	fromScale = function(x, y) return ud2(ud(f32(x or 0), 0), ud(f32(y or 0), 0)) end,
	fromOffset = function(x, y) return ud2(ud(0, int(x)), ud(0, int(y))) end,
}
UDim2_.__add = function(a, b) return ud2(a.X + b.X, a.Y + b.Y) end
UDim2_.__sub = function(a, b) return ud2(a.X - b.X, a.Y - b.Y) end
UDim2_.__unm = function(a) return ud2(-a.X, -a.Y) end
function UDim2m.Lerp(a, b, k)
	local function one(p, q) return ud(p.Scale + (q.Scale - p.Scale) * k, math.round(p.Offset + (q.Offset - p.Offset) * k)) end
	return ud2(one(a.X, b.X), one(a.Y, b.Y))
end
local Rect_ = plain("Rect", { "Min", "Max" }, { getWidth = function(a) return a.Max.X - a.Min.X end, getHeight = function(a) return a.Max.Y - a.Min.Y end })
T.Rect = { new = function(a, b, c, d)
	if rawtype(a) == "table" then return setmt({ Min = a, Max = b }, Rect_) end
	return setmt({ Min = v2(a or 0, b or 0), Max = v2(c or 0, d or 0) }, Rect_)
end }
local Range_ = plain("NumberRange", { "Min", "Max" })
T.NumberRange = { new = function(a, b) return setmt({ Min = f32(a), Max = f32(b or a) }, Range_) end }
local NK = plain("NumberSequenceKeypoint", { "Time", "Value", "Envelope" })
T.NumberSequenceKeypoint = { new = function(t, v, e) return setmt({ Time = f32(t), Value = f32(v), Envelope = f32(e or 0) }, NK) end }
local CK = plain("ColorSequenceKeypoint", { "Time", "Value" })
T.ColorSequenceKeypoint = { new = function(t, v) return setmt({ Time = f32(t), Value = v }, CK) end }
local function sequence(name, point, mt, is)
	local S = { __kind = name }
	kind[S] = name
	S.__index = function(_, k) error(tostring(k) .. " is not a valid member of " .. name, 2) end
	S.__eq = function(a, b) if #a.Keypoints ~= #b.Keypoints then return false end for i, k in a.Keypoints do if k ~= b.Keypoints[i] then return false end end return true end
	S.__tostring = function(a) local t = {} for i, k in a.Keypoints do t[i] = tostring(k) end return table.concat(t, " ") end
	T[name] = { new = function(a, b)
		if is(a) then return setmt({ Keypoints = { point(0, a), point(1, if b ~= nil then b else a) } }, S) end
		if rawtype(a) ~= "table" or #a == 0 then error("Invalid arguments to constructor", 2) end
		for _, k in a do if getmt(k) ~= mt then error("Invalid arguments to constructor", 2) end end
		return setmt({ Keypoints = table.clone(a) }, S)
	end }
end
sequence("NumberSequence", T.NumberSequenceKeypoint.new, NK, function(x) return rawtype(x) == "number" end)
sequence("ColorSequence", T.ColorSequenceKeypoint.new, CK, function(x) return getmt(x) == K end)
local Region_ = plain("Region3", { "CFrame", "Size" }, { ExpandToGrid = function(a, res)
	local lo, hi = a.CFrame.Position - a.Size / 2, a.CFrame.Position + a.Size / 2
	return T.Region3.new(vector.floor(lo / res) * res, vector.ceil(hi / res) * res)
end })
T.Region3 = { new = function(lo, hi) return setmt({ CFrame = mk((lo + hi) / 2, XA, YA, ZA), Size = hi - lo }, Region_) end }
local Phys_ = plain("PhysicalProperties", { "Density", "Friction", "Elasticity", "FrictionWeight", "ElasticityWeight" })
T.PhysicalProperties = { new = function(a, b, c, d, e)
	if rawtype(a) ~= "number" then a, b, c, d, e = 0.7, 0.3, 0.5, 1, 1 end
	return setmt({ Density = clamp(a, 0.01, 100), Friction = clamp(b or 0, 0, 2), Elasticity = clamp(c or 0, 0, 1), FrictionWeight = d or 1, ElasticityWeight = e or 1 }, Phys_)
end }
local Ray_ = plain("Ray", { "Origin", "Direction" })
T.Ray = { new = function(o, d) return setmt({ Origin = o, Direction = d }, Ray_) end }

-- Names ----------------------------------------------------------------------------------------------------------------------
local Item = { __kind = "EnumItem" }
kind[Item] = "EnumItem"
Item.__index = function(_, k) error(`attempt to get an unknown field '{k}'`, 2) end
Item.__newindex = function() error("an EnumItem can't be changed", 2) end
Item.__tostring = function(a) return "Enum." .. a.EnumType.Name .. "." .. a.Name end
local One = { __kind = "Enum" }
kind[One] = "Enum"
local ITEMS = setmt({}, { __mode = "k" })
One.__index = function(a, k)
	if k == "GetEnumItems" then return function(s) return table.clone(ITEMS[s]) end
	elseif k == "FromName" then return function(s, n) return rawget(s, n) end
	elseif k == "FromValue" then return function(s, n) for _, i in ITEMS[s] do if i.Value == n then return i end end return nil end end
	error(`The enum item '{k}' does not exist for enum '{rawget(a, "Name")}'`, 2)
end
One.__tostring = function(a) return "Enum." .. rawget(a, "Name") end
local All = { __kind = "Enums" }
kind[All] = "Enums"
All.__index = function(_, k) error(`The enum '{k}' does not exist`, 2) end
All.__tostring = function() return "Enum" end
T.Enum = setmt({}, All)
function T.enum(name, items) -- { { name, value }, ... }
	local e = setmt({}, One)
	local list = {}
	for i, x in items do
		local it = setmt({ Name = x[1], Value = x[2], EnumType = e }, Item)
		list[i] = it
		rawset(e, x[1], it)
	end
	rawset(e, "Name", rawget(e, "Name") or name)
	ITEMS[e] = list
	rawset(T.Enum, name, e)
end

local FontMeta = plain("Font", { "Family", "Weight", "Style" }, { getBold = function(a) return a.Weight.Value >= 600 end })
local Font = {}
function Font.new(family, weight, style) return setmt({ Family = family, Weight = weight or T.Enum.FontWeight.Regular, Style = style or T.Enum.FontStyle.Normal }, FontMeta) end
function Font.fromName(n, w, s) return Font.new("rbxasset://fonts/families/" .. n .. ".json", w, s) end
function Font.fromId(n, w, s) return Font.new("rbxassetid://" .. n, w, s) end
function Font.fromEnum(e) return Font.fromName(e.Name) end
T.Font = Font

local Brick_ = plain("BrickColor", { "Name" })
T.brick = function(name, number, c) return setmt({ Name = name, Number = number, Color = c, r = c.R, g = c.G, b = c.B }, Brick_) end
T.BrickColor = { new = function(n) return T.brick(tostring(n), 194, Color3.fromRGB(163, 162, 165)) end }

return T
