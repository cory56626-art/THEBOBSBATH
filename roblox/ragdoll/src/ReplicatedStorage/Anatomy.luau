--!strict
-- Anatomy: what is inside a dummy, and what a bullet, a blade, a fragment or a blow passes through on its way in.
-- None of it is visible: it is data, laid out in each body part's own space.
--
-- Pure logic with no Roblox types, so tests/anatomy.test.luau runs it outside Roblox. Points are { x, y, z } arrays
-- in studs, in a body part's own space: the part's centre at 0, +X the dummy's right, +Y up, -Z its front.
-- Structures are laid out against Roblox's default R15 body (REF) and stretched per axis to the box the body's flesh fills
-- (FLESH): clothes, hats and hair stick out of that box, so a shot through a hat brim or a coat tail touches nothing.
--
--   local path = Anatomy.trace({ { name = "Head", size = {..}, inset = {..}, o = {..}, d = {..} }, ... }, power, thick, rng)
--   path.hits = { { part = "Head", def = <structure>, t = 1.42, at = { entry point in that part } }, ... }
--
-- Kinds of structure:
--   brain, stem      destroyed = dead at once
--   cord             spinal cord; level C (neck: paralysed from the neck down, stops breathing), T or L (legs)
--   vert             a vertebra (the bone round the cord)
--   heart            cardiac arrest
--   lung, airway     breathing
--   artery           fast bleeding; `ext` arteries spurt out of the wound
--   organ            solid organs (liver, spleen, kidneys): heavy internal bleeding
--   gut              stomach and intestines: slow bleeding, pain
--   bone             the shaft of the part's own bone (femur, humerus...); `chance` for bones with gaps (ribs, pelvis)
--   jaw              the jaw: a knock here knocks them out

local Anatomy = {}

export type V = { number }
export type Def = {
	id: string,
	name: string,
	kind: string,
	ell: boolean, -- ellipsoid (c, r) or capsule (a, b, rad)
	c: V,
	r: V,
	a: V,
	b: V,
	rad: number,
	bleed: number,
	level: string?,
	side: string?,
	ext: boolean?, -- an artery near the skin: it spurts
	chance: number?, -- a bone with gaps: odds a path through it meets bone
	cost: number, -- how much a path loses crossing it (studs of flesh)
}
export type Hit = { part: string, def: Def, t: number, at: V }
export type PartRay = { name: string, size: V, inset: V?, o: V, d: V }
export type Path = { hits: { Hit }, entry: { part: string, t: number, at: V }?, stopped: boolean, spans: number }

-- Roblox's default R15 part sizes: what the structures below are measured against
Anatomy.REF = {
	Head = { 1.159, 1.182, 1.161 },
	UpperTorso = { 1.943, 1.698, 1.004 },
	LowerTorso = { 1.991, 0.401, 1.004 },
	UpperArm = { 1.001, 1.242, 1.002 },
	LowerArm = { 1.001, 1.118, 1.002 },
	Hand = { 0.984, 0.316, 1.028 },
	UpperLeg = { 0.993, 1.363, 0.973 },
	LowerLeg = { 0.993, 1.301, 0.973 },
	Foot = { 1.009, 0.312, 1.001 },
} :: { [string]: V }

-- Where the flesh of each part is, measured from the joint it hangs on (the part's own Motor6D): lowest and highest
-- x, y, z in studs, for the right side. Every character has the same body under its clothes (tools/dummies/body.py).
Anatomy.FLESH = {
	Head = { { -0.5, -0.06, -0.64 }, { 0.5, 1.21, 0.52 } },
	UpperTorso = { { -0.85, -0.04, -0.58 }, { 0.85, 1.96, 0.53 } },
	LowerTorso = { { -0.66, -0.44, -0.41 }, { 0.66, 0.26, 0.48 } },
	UpperArm = { { -0.06, -0.92, -0.28 }, { 0.5, 0.2, 0.35 } },
	LowerArm = { { -0.21, -0.89, -0.2 }, { 0.26, 0.07, 0.25 } },
	Hand = { { -0.26, -0.76, -0.36 }, { 0.12, 0.02, 0.2 } },
	UpperLeg = { { -0.36, -1.2, -0.4 }, { 0.35, 0.15, 0.43 } },
	LowerLeg = { { -0.31, -1.15, -0.34 }, { 0.33, 0.04, 0.42 } },
	Foot = { { -0.24, -0.31, -0.89 }, { 0.36, 0.09, 0.29 } },
} :: { [string]: { V } }

local function ell(id: string, name: string, kind: string, c: V, r: V, extra: { [string]: any }?): Def
	local d: any = { id = id, name = name, kind = kind, ell = true, c = c, r = r, a = c, b = c, rad = 0, bleed = 0, cost = 0 }
	for k, v in extra or {} do
		d[k] = v
	end
	return d
end

local function cap(id: string, name: string, kind: string, a: V, b: V, rad: number, extra: { [string]: any }?): Def
	local d: any = { id = id, name = name, kind = kind, ell = false, c = a, r = { rad, rad, rad }, a = a, b = b, rad = rad, bleed = 0, cost = 0 }
	for k, v in extra or {} do
		d[k] = v
	end
	return d
end

-- Every structure, by kind of part. Limbs are laid out for the right side (their inside is -X) and mirrored.
local LAYOUT: { [string]: { Def } } = {
	Head = {
		ell("skull", "Skull", "bone", { 0, 0.12, 0.03 }, { 0.52, 0.47, 0.55 }, { cost = 0.5 }),
		ell("brain", "Brain", "brain", { 0, 0.14, 0.05 }, { 0.42, 0.34, 0.46 }),
		ell("stem", "Brainstem", "stem", { 0, -0.2, 0.2 }, { 0.12, 0.2, 0.13 }),
		ell("jaw", "Jaw", "jaw", { 0, -0.38, -0.2 }, { 0.36, 0.18, 0.32 }, { cost = 0.25, bleed = 0.4 }),
		cap("vertC", "Neck vertebrae", "vert", { 0, -0.62, 0.16 }, { 0, -0.28, 0.18 }, 0.14, { level = "C", cost = 0.45 }),
		cap("cordC", "Spinal cord (neck)", "cord", { 0, -0.62, 0.16 }, { 0, -0.28, 0.18 }, 0.075, { level = "C" }),
		cap("airway", "Windpipe", "airway", { 0, -0.62, -0.1 }, { 0, -0.32, -0.12 }, 0.08, { bleed = 0.6 }),
		cap("carotidL", "Left carotid artery", "artery", { -0.2, -0.62, -0.06 }, { -0.22, -0.3, -0.08 }, 0.065,
			{ bleed = 6, ext = true, side = "L" }),
		cap("carotidR", "Right carotid artery", "artery", { 0.2, -0.62, -0.06 }, { 0.22, -0.3, -0.08 }, 0.065,
			{ bleed = 6, ext = true, side = "R" }),
	},
	UpperTorso = {
		ell("ribs", "Ribs", "bone", { 0, 0.22, 0 }, { 0.8, 0.66, 0.5 }, { chance = 0.55, cost = 0.35 }),
		ell("heart", "Heart", "heart", { -0.12, 0.12, -0.14 }, { 0.24, 0.26, 0.2 }, { bleed = 4 }),
		ell("lungL", "Left lung", "lung", { -0.4, 0.24, 0.04 }, { 0.3, 0.46, 0.36 }, { bleed = 0.5, side = "L" }),
		ell("lungR", "Right lung", "lung", { 0.4, 0.24, 0.04 }, { 0.32, 0.48, 0.36 }, { bleed = 0.5, side = "R" }),
		cap("aorta", "Aorta", "artery", { -0.06, 0.5, -0.04 }, { -0.08, -0.85, 0.22 }, 0.085, { bleed = 9 }),
		cap("subclavL", "Left subclavian artery", "artery", { -0.2, 0.72, -0.12 }, { -0.75, 0.66, -0.08 }, 0.065,
			{ bleed = 3, ext = true, side = "L" }),
		cap("subclavR", "Right subclavian artery", "artery", { 0.2, 0.72, -0.12 }, { 0.75, 0.66, -0.08 }, 0.065,
			{ bleed = 3, ext = true, side = "R" }),
		cap("vertT", "Thoracic spine", "vert", { 0, 0.88, 0.34 }, { 0, -0.88, 0.34 }, 0.14, { level = "T", cost = 0.45 }),
		cap("cordT", "Spinal cord (back)", "cord", { 0, 0.88, 0.34 }, { 0, -0.88, 0.34 }, 0.07, { level = "T" }),
		ell("liver", "Liver", "organ", { 0.36, -0.4, -0.04 }, { 0.42, 0.24, 0.34 }, { bleed = 1.6 }),
		ell("spleen", "Spleen", "organ", { -0.55, -0.3, 0.14 }, { 0.17, 0.16, 0.16 }, { bleed = 1.3 }),
		ell("stomach", "Stomach", "gut", { -0.28, -0.42, -0.2 }, { 0.28, 0.2, 0.2 }, { bleed = 0.35 }),
		ell("kidneyL", "Left kidney", "organ", { -0.33, -0.72, 0.26 }, { 0.14, 0.2, 0.12 }, { bleed = 1.0, side = "L" }),
		ell("kidneyR", "Right kidney", "organ", { 0.33, -0.76, 0.26 }, { 0.14, 0.2, 0.12 }, { bleed = 1.0, side = "R" }),
		ell("gut", "Intestines", "gut", { 0, -0.78, -0.16 }, { 0.58, 0.2, 0.3 }, { bleed = 0.3 }),
	},
	LowerTorso = {
		ell("pelvis", "Pelvis", "bone", { 0, 0, 0.04 }, { 0.82, 0.3, 0.46 }, { chance = 0.5, cost = 0.45 }),
		cap("vertL", "Lumbar spine", "vert", { 0, 0.22, 0.32 }, { 0, -0.22, 0.3 }, 0.15, { level = "L", cost = 0.45 }),
		cap("cordL", "Spinal cord (low back)", "cord", { 0, 0.22, 0.32 }, { 0, -0.22, 0.3 }, 0.075, { level = "L" }),
		ell("gut", "Intestines", "gut", { 0, 0.02, -0.18 }, { 0.62, 0.22, 0.3 }, { bleed = 0.3 }),
		cap("iliacL", "Left iliac artery", "artery", { -0.12, 0.22, 0.08 }, { -0.42, -0.22, -0.12 }, 0.075,
			{ bleed = 3.5, side = "L" }),
		cap("iliacR", "Right iliac artery", "artery", { 0.12, 0.22, 0.08 }, { 0.42, -0.22, -0.12 }, 0.075,
			{ bleed = 3.5, side = "R" }),
	},
	UpperLeg = {
		cap("femur", "Femur", "bone", { 0.03, 0.7, 0.02 }, { -0.02, -0.7, 0.04 }, 0.12, { cost = 0.55 }),
		cap("femoral", "femoral artery", "artery", { -0.2, 0.7, -0.16 }, { -0.1, -0.55, 0.06 }, 0.07, { bleed = 3, ext = true }),
	},
	LowerLeg = {
		cap("tibia", "Tibia", "bone", { -0.04, 0.67, -0.1 }, { -0.04, -0.67, -0.08 }, 0.11, { cost = 0.55 }),
		cap("popliteal", "popliteal artery", "artery", { 0, 0.67, 0.2 }, { 0, 0.25, 0.16 }, 0.06, { bleed = 1.5, ext = true }),
	},
	Foot = {
		ell("footBones", "Foot bones", "bone", { 0, 0, 0 }, { 0.42, 0.15, 0.45 }, { chance = 0.7, cost = 0.35 }),
	},
	UpperArm = {
		cap("humerus", "Humerus", "bone", { 0, 0.64, 0 }, { 0, -0.64, 0 }, 0.1, { cost = 0.5 }),
		cap("brachial", "brachial artery", "artery", { -0.16, 0.62, -0.04 }, { -0.12, -0.62, -0.12 }, 0.06,
			{ bleed = 1.8, ext = true }),
	},
	LowerArm = {
		cap("forearm", "Forearm bones", "bone", { 0, 0.58, 0 }, { 0, -0.58, 0 }, 0.11, { cost = 0.5 }),
		cap("radial", "radial artery", "artery", { -0.08, 0.3, -0.1 }, { -0.1, -0.56, -0.12 }, 0.05, { bleed = 0.8, ext = true }),
	},
	Hand = {
		ell("handBones", "Hand bones", "bone", { 0, 0, 0 }, { 0.3, 0.15, 0.4 }, { chance = 0.6, cost = 0.3 }),
	},
}
Anatomy.LAYOUT = LAYOUT

-- "LeftUpperLeg" -> "UpperLeg", "Left"
function Anatomy.kindOf(partName: string): (string, string?)
	local side, rest = partName:match("^(Left)(.+)$")
	if not side then
		side, rest = partName:match("^(Right)(.+)$")
	end
	if side and rest and LAYOUT[rest] then
		return rest, side
	end
	return partName, nil
end

-- the box a part's flesh fills: its centre (from the joint) and its size
function Anatomy.flesh(partName: string): (V, V)
	local kind, side = Anatomy.kindOf(partName)
	local f = Anatomy.FLESH[kind]
	local lo, hi = f[1], f[2]
	local c = { (lo[1] + hi[1]) / 2, (lo[2] + hi[2]) / 2, (lo[3] + hi[3]) / 2 }
	if side == "Left" then
		c[1] = -c[1]
	end
	return c, { hi[1] - lo[1], hi[2] - lo[2], hi[3] - lo[3] }
end

-- the structures inside one named part, mirrored and named for its side (cached)
local cache: { [string]: { Def } } = {}
function Anatomy.defs(partName: string): { Def }
	local got = cache[partName]
	if got then
		return got
	end
	local kind, side = Anatomy.kindOf(partName)
	local list = LAYOUT[kind] or {}
	if side then
		local m = if side == "Left" then -1 else 1
		local s = side:sub(1, 1)
		local out = {}
		for _, d in list do
			local c: any = table.clone(d)
			c.c = { d.c[1] * m, d.c[2], d.c[3] }
			c.a = { d.a[1] * m, d.a[2], d.a[3] }
			c.b = { d.b[1] * m, d.b[2], d.b[3] }
			c.id = d.id .. s
			c.side = s
			if d.kind == "artery" then
				c.name = side .. " " .. d.name
			elseif d.kind == "bone" then
				c.name = side .. " " .. d.name
			end
			table.insert(out, c)
		end
		list = out
	end
	cache[partName] = list
	return list
end

-- every structure id there is, with its definition (both sides)
function Anatomy.all(): { [string]: Def }
	local out = {}
	for _, p in { "Head", "UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm",
		"RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg",
		"RightFoot" } do
		for _, d in Anatomy.defs(p) do
			out[d.id] = d
		end
	end
	return out
end

-------------------------------------------------------------------------------- geometry (arrays, no Roblox types)
local function dot(a: V, b: V): number
	return a[1] * b[1] + a[2] * b[2] + a[3] * b[3]
end

-- where a ray o + d*t is inside a box of half-size h: t0, t1 (or nil)
function Anatomy.box(h: V, o: V, d: V): (number?, number?)
	local t0, t1 = -math.huge, math.huge
	for i = 1, 3 do
		if math.abs(d[i]) < 1e-9 then
			if math.abs(o[i]) > h[i] then
				return nil, nil
			end
		else
			local a = (-h[i] - o[i]) / d[i]
			local b = (h[i] - o[i]) / d[i]
			if a > b then
				a, b = b, a
			end
			t0 = math.max(t0, a)
			t1 = math.min(t1, b)
			if t0 > t1 then
				return nil, nil
			end
		end
	end
	return t0, t1
end

-- first t in [t0, t1] where o + d*t is inside the ellipsoid (c, r) grown by `grow`
local function hitEllipsoid(c: V, r: V, grow: number, o: V, d: V, t0: number, t1: number): number?
	local q0 = { (o[1] - c[1]) / (r[1] + grow), (o[2] - c[2]) / (r[2] + grow), (o[3] - c[3]) / (r[3] + grow) }
	local qd = { d[1] / (r[1] + grow), d[2] / (r[2] + grow), d[3] / (r[3] + grow) }
	local A = dot(qd, qd)
	local B = 2 * dot(q0, qd)
	local C = dot(q0, q0) - 1
	if A < 1e-12 then
		return if C <= 0 then t0 else nil
	end
	local disc = B * B - 4 * A * C
	if disc < 0 then
		return nil
	end
	local sq = math.sqrt(disc)
	local ta, tb = (-B - sq) / (2 * A), (-B + sq) / (2 * A)
	if tb < t0 or ta > t1 then
		return nil
	end
	return math.max(ta, t0)
end

-- the t in [t0, t1] where o + d*t comes closest to the segment a-b, if that is within `rad`
local function hitCapsule(a: V, b: V, rad: number, o: V, d: V, t0: number, t1: number): number?
	-- closest points between segment P(t) = p0 + u*s (s in 0..1) and Q = a + v*w (w in 0..1)
	local p0 = { o[1] + d[1] * t0, o[2] + d[2] * t0, o[3] + d[3] * t0 }
	local u = { d[1] * (t1 - t0), d[2] * (t1 - t0), d[3] * (t1 - t0) }
	local v = { b[1] - a[1], b[2] - a[2], b[3] - a[3] }
	local wv = { p0[1] - a[1], p0[2] - a[2], p0[3] - a[3] }
	local aa, bb, cc = dot(u, u), dot(u, v), dot(v, v)
	local dd, ee = dot(u, wv), dot(v, wv)
	local s, w
	local den = aa * cc - bb * bb
	if aa < 1e-12 then
		s = 0
		w = if cc > 1e-12 then math.clamp(ee / cc, 0, 1) else 0
	else
		if den > 1e-12 then
			s = math.clamp((bb * ee - cc * dd) / den, 0, 1)
		else
			s = 0
		end
		w = if cc > 1e-12 then (bb * s + ee) / cc else 0
		if w < 0 then
			w = 0
			s = math.clamp(-dd / aa, 0, 1)
		elseif w > 1 then
			w = 1
			s = math.clamp((bb - dd) / aa, 0, 1)
		end
	end
	local pa = { p0[1] + u[1] * s - (a[1] + v[1] * w), p0[2] + u[2] * s - (a[2] + v[2] * w), p0[3] + u[3] * s - (a[3] + v[3] * w) }
	if dot(pa, pa) > rad * rad then
		return nil
	end
	-- report where the path enters the tube, not the closest point: back off along the path
	local depth = math.sqrt(math.max(0, rad * rad - dot(pa, pa)))
	local len = math.sqrt(aa)
	local tc = t0 + s * (t1 - t0)
	if len > 1e-9 then
		tc -= depth / len * (t1 - t0)
	end
	return math.max(t0, tc)
end

-- the structures a path crosses inside one part, scaled to the part's real size
local function cross(partName: string, size: V, o: V, d: V, t0: number, t1: number, thick: number): { { def: Def, t: number } }
	local kind = Anatomy.kindOf(partName)
	local ref = Anatomy.REF[kind] or size
	local s = { size[1] / ref[1], size[2] / ref[2], size[3] / ref[3] }
	local sr = (s[1] + s[3]) * 0.5
	local out = {}
	for _, def in Anatomy.defs(partName) do
		local t
		if def.ell then
			local c = { def.c[1] * s[1], def.c[2] * s[2], def.c[3] * s[3] }
			local r = { def.r[1] * s[1], def.r[2] * s[2], def.r[3] * s[3] }
			t = hitEllipsoid(c, r, thick, o, d, t0, t1)
		else
			local a = { def.a[1] * s[1], def.a[2] * s[2], def.a[3] * s[3] }
			local b = { def.b[1] * s[1], def.b[2] * s[2], def.b[3] * s[3] }
			t = hitCapsule(a, b, def.rad * sr + thick, o, d, t0, t1)
		end
		if t then
			table.insert(out, { def = def, t = t })
		end
	end
	table.sort(out, function(x, y)
		return x.t < y.t
	end)
	return out
end

-- Follow a straight path (one ray, the same t along every part: rigid moves keep it) through a body.
-- `power` is how many studs of flesh it can cross (bones cost extra); `thick` widens it (a blade, a blow);
-- `rng` returns 0..1, for bones with gaps; `boneCost` scales what bones take out of it (0 for a blow: the force
-- spreads rather than drills). Only the visible body counts: each part's box is shrunk by its inset.
function Anatomy.trace(parts: { PartRay }, power: number, thick: number, rng: (() -> number)?, boneCost: number?): Path
	local rand = rng or math.random
	local costScale = boneCost or 1
	local spans = {}
	for _, p in parts do
		local inset = p.inset or { 0, 0, 0 }
		local h = {
			math.max(0.02, p.size[1] / 2 - math.max(0, inset[1])),
			math.max(0.02, p.size[2] / 2 - math.max(0, inset[2])),
			math.max(0.02, p.size[3] / 2 - math.max(0, inset[3])),
		}
		local t0, t1 = Anatomy.box(h, p.o, p.d)
		if t0 and t1 and t1 > 0 then
			table.insert(spans, { p = p, t0 = math.max(0, t0), t1 = t1 })
		end
	end
	table.sort(spans, function(a, b)
		return a.t0 < b.t0
	end)
	local path: Path = { hits = {}, entry = nil, stopped = false, spans = #spans }
	local energy = power
	for _, sp in spans do
		local p = sp.p
		local at = { p.o[1] + p.d[1] * sp.t0, p.o[2] + p.d[2] * sp.t0, p.o[3] + p.d[3] * sp.t0 }
		if not path.entry then
			path.entry = { part = p.name, t = sp.t0, at = at }
		end
		local tEnd = sp.t1
		local cur = sp.t0
		local found = cross(p.name, p.size, p.o, p.d, sp.t0, sp.t1, thick)
		local stopAt = nil
		for _, f in found do
			-- flesh up to here
			energy -= (f.t - cur)
			cur = f.t
			if energy <= 0 then
				stopAt = cur
				break
			end
			local def = f.def
			if def.chance and rand() > def.chance then
				continue -- through a gap
			end
			table.insert(path.hits, { part = p.name, def = def, t = f.t, at = at })
			energy -= def.cost * costScale
			if energy <= 0 then
				stopAt = f.t
				break
			end
		end
		if stopAt then
			path.stopped = true
			break
		end
		energy -= (tEnd - cur)
		if energy <= 0 then
			path.stopped = true
			break
		end
	end
	return path
end

-- the worst of some injured structures, for the pop-up
local RANK = { brain = 1, stem = 1, cord = 2, heart = 3, artery = 4, airway = 5, lung = 6, organ = 7, vert = 8, gut = 9, jaw = 10 }
function Anatomy.worst(defs: { Def }): Def?
	local best, br = nil, math.huge
	for _, d in defs do
		local r = RANK[d.kind]
		if r and r < br then
			best, br = d, r
		end
	end
	return best
end

return Anatomy
