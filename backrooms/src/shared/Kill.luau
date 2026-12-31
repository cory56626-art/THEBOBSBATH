--!strict
--!native
-- How it ends, second by second.  Everybody works the same thing out from where he stood when he touched somebody, so it needs no sending:
-- up to his face, into the floor, the camera flies, he drags the body round a corner.  Nothing.  Then he comes back for the camera.
local Place = require(script.Parent.Place)
local Beat = require(script.Parent.Beat)
local Clips = require(script.Parent.Clips)

local Kill = {}
local STILL, SLAM, TURN, GO = Clips.kill.still, Clips.kill.slam, Clips.kill.turn, Clips.kill.go
Kill.STILL, Kill.SLAM, Kill.TURN, Kill.GO = STILL, SLAM, TURN, GO
Kill.BODY = 3.75 -- studs in front of him, where you hit the floor
Kill.LENS = 0.42 -- how high the camera's eye is once it lies there
local NOTHING = 1.0 -- seconds of an empty hallway
local BLUE = 1.6 -- seconds of NO SIGNAL
local RUN = Beat.run.dist[#Beat.run.dist] / Beat.run.length -- studs a second
local ROLLS = 2.03 -- how far he still rolls over the foot he stops on
local STEP = 0.5
local TRAIL = 8 -- how far behind him the last of you comes
local TURNS = math.rad(9)

type Track = { x: { number }, z: { number }, yaw: { number }, length: number }
export type Plan = {
	x: number, z: number, yaw: number, bx: number, bz: number, lx: number, lz: number, look: number,
	out: Track, back: Track, gone: number, again: number, stomp: number, done: number, from: number, score: number, bend: number,
}

local function ss(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function wrap(a: number): number return (a + math.pi) % (2 * math.pi) - math.pi end

-- a list of corners as a smooth line, a point every half stud, never turning on the spot
local function track(points: { { number } }): Track
	local round = {}
	for i, p in points do
		local a, b = points[i - 1], points[i + 1]
		if a and b then
			local la, lb = math.sqrt((a[1] - p[1]) ^ 2 + (a[2] - p[2]) ^ 2), math.sqrt((b[1] - p[1]) ^ 2 + (b[2] - p[2]) ^ 2)
			local ca, cb = math.min(1.8, la * 0.4) / math.max(la, 0.01), math.min(1.8, lb * 0.4) / math.max(lb, 0.01)
			local ax, az, bx, bz = p[1] + (a[1] - p[1]) * ca, p[2] + (a[2] - p[2]) * ca, p[1] + (b[1] - p[1]) * cb, p[2] + (b[2] - p[2]) * cb
			for k = 0, 4 do
				local t = k / 4
				local u = 1 - t
				table.insert(round, { u * u * ax + 2 * u * t * p[1] + t * t * bx, u * u * az + 2 * u * t * p[2] + t * t * bz })
			end
		else
			table.insert(round, p)
		end
	end
	local xs, zs, left = { round[1][1] }, { round[1][2] }, STEP
	local length = 0
	for i = 2, #round do
		local a, b = round[i - 1], round[i]
		local d = math.sqrt((b[1] - a[1]) ^ 2 + (b[2] - a[2]) ^ 2)
		length += d
		local at = left
		while at <= d do
			table.insert(xs, a[1] + (b[1] - a[1]) * at / d)
			table.insert(zs, a[2] + (b[2] - a[2]) * at / d)
			at += STEP
		end
		left = at - d
	end
	table.insert(xs, round[#round][1])
	table.insert(zs, round[#round][2])
	-- he faces the way the line goes, seen over a few studs, so he leans round a corner
	local yaw, n = {}, #xs
	for i = 1, n do
		local p, q = math.max(1, i - 4), math.min(n, i + 5)
		local dx, dz = xs[q] - xs[p], zs[q] - zs[p]
		yaw[i] = dx * dx + dz * dz > 0.01 and math.atan2(-dx, -dz) or yaw[i - 1] or 0
	end
	-- never quicker than TURNS a step: too sharp a corner is begun earlier and finished later
	for _ = 1, 2 do
		for i = 2, n do yaw[i] = yaw[i - 1] + math.clamp(wrap(yaw[i] - yaw[i - 1]), -TURNS, TURNS) end
		for i = n - 1, 1, -1 do yaw[i] = yaw[i + 1] + math.clamp(wrap(yaw[i] - yaw[i + 1]), -TURNS, TURNS) end
	end
	if n > 2 then yaw[n] = yaw[n - 1] end
	return { x = xs, z = zs, yaw = yaw, length = length }
end
local function along(t: Track, s: number): (number, number, number)
	local n = #t.x
	local f = math.clamp(s / STEP, 0, n - 1)
	local i = math.min(math.floor(f), n - 2)
	f = math.min(f - i, 1)
	local full = (n - 2) * STEP -- the last piece is shorter than the others
	if s > full then i, f = n - 2, math.min(1, (s - full) / math.max(0.001, t.length - full)) end
	local a, b = i + 1, i + 2
	return t.x[a] + (t.x[b] - t.x[a]) * f, t.z[a] + (t.z[b] - t.z[a]) * f, t.yaw[a] + wrap(t.yaw[b] - t.yaw[a]) * f
end
-- studs run after t seconds from standing, and how long a distance takes: the same ramp his feet have (Beat)
local RAMP = Beat.run.ramp
local function ran(t: number): number
	local u = math.clamp(t / RAMP, 0, 1)
	return RUN * (RAMP * (u ^ 3 - u ^ 4 / 2) + math.max(0, t - RAMP))
end
local function takes(s: number): number return s / RUN + RAMP / 2 end

local function hidden(lx: number, lz: number, x: number, z: number): boolean
	if Place.clear(lx, lz, x, z, 0.01) then return false end -- the camera lies on the floor: from down there low things are in the way too
	local dx, dz = x - lx, z - lz
	local d = math.max(0.1, math.sqrt(dx * dx + dz * dz))
	local px, pz = -dz / d * 1.6, dx / d * 1.6
	return not Place.clear(lx, lz, x + px, z + pz, 0.01) and not Place.clear(lx, lz, x - px, z - pz, 0.01)
end

-- x, z, yaw: where he stands when he has you.  pause: called now and then, so it never holds up a frame
function Kill.plan(x: number, z: number, yaw: number, pause: (() -> ())?): Plan
	local fx, fz = -math.sin(yaw), -math.cos(yaw)
	local bx, bz = x + fx * Kill.BODY, z + fz * Kill.BODY
	local rest = pause or function() end
	-- the ways he could drag you: back the way he came, more or less
	local ways, far = {}, {}
	for _, s in Place.around(x, z, 11, 34) do
		local dx, dz = s[1] - x, s[2] - z
		table.insert(far, { s[1], s[2], -(dx * fx + dz * fz) / math.sqrt(dx * dx + dz * dz) })
	end
	table.sort(far, function(a, b) return a[3] > b[3] or a[3] == b[3] and a[1] * 1000 + a[2] < b[1] * 1000 + b[2] end)
	for i = 1, math.min(26, #far) do
		local way, long = Place.way(x, z, far[i][1], far[i][2])
		if way and long < 46 then
			local pts = { { x, z } }
			for _, p in way do table.insert(pts, p) end
			local first = pts[2]
			local l = math.max(0.1, math.sqrt((first[1] - x) ^ 2 + (first[2] - z) ^ 2))
			table.insert(ways, { line = track(pts), dx = (first[1] - x) / l, dz = (first[2] - z) / l, back = far[i][3] })
		end
		rest()
	end
	-- where the camera can come to lie: past you, with a clear look at him and down the hall
	local best: any = nil
	for _, far_ in { 6.8, 5.6, 4.6, 3.8 } do
		for _, deg in { 0, 18, -18, 36, -36, 54, -54, 75, -75, 100, -100, 130, -130 } do
			local a = yaw + math.rad(deg)
			local lx, lz = bx - math.sin(a) * far_, bz - math.cos(a) * far_
			if lx > 1.2 and lz > 1.2 and lx < Place.width - 1.2 and lz < Place.depth - 1.2 and Place.clear(bx, bz, lx, lz, 0.5) and Place.clear(lx, lz, lx, lz, 1.1) and Place.clear(lx, lz, x, z, 0.2) and not Place.wet(lx, lz) then
				for _, w in ways do
					-- how long can the camera see him go?
					local s, gone = 0, nil
					while s <= w.line.length do
						local hx, hz = along(w.line, s)
						if hidden(lx, lz, hx, hz) then
							gone = gone or s
							if s - gone >= TRAIL then break end
						else
							gone = nil
						end
						s += 1
					end
					local px, pz = x - lx, z - lz
					local l = math.max(0.1, math.sqrt(px * px + pz * pz))
					local straight = (px * w.dx + pz * w.dz) / l -- 1: right down the middle of the picture
					local score = straight * 1.6 + w.back * 0.4 - math.abs(deg) / 90 * 0.7 - (6.8 - far_) * 0.12
					if gone then score += 2 - math.abs(gone - 19) / 14 - math.max(0, gone + TRAIL - w.line.length) * 0.16 else score -= 1 + math.abs(w.line.length - 30) / 20 end
					if not best or score > best.score then best = { score = score, lx = lx, lz = lz, line = w.line, gone = gone, dx = w.dx, dz = w.dz } end
				end
				rest()
			end
		end
		if best and best.score > 2 then break end
	end
	if not best then
		-- squeezed into the very smallest corner: the camera lies where you do
		best = { score = -9, lx = bx, lz = bz, line = ways[1] and ways[1].line or track({ { x, z }, { x - fx * 6, z - fz * 6 } }), dx = -fx, dz = -fz }
	end
	local lx, lz = best.lx, best.lz
	local s = math.min(best.line.length, best.gone and best.gone + TRAIL or 34)
	local pts = {}
	for q = 0, s, STEP do local hx, hz = along(best.line, q) table.insert(pts, { hx, hz }) end
	local hx, hz = along(best.line, s)
	table.insert(pts, { hx, hz })
	local out = best.line
	out = { x = {}, z = {}, yaw = {}, length = s }
	for i, p in pts do
		out.x[i], out.z[i] = p[1], p[2]
		local _, _, a = along(best.line, math.min(s, (i - 1) * STEP))
		out.yaw[i] = a
	end
	-- and back: his foot comes down on the lens
	local way = Place.way(hx, hz, lx, lz)
	local ahead = ROLLS + 0.35 -- it is the right foot, a little ahead of him and to the side
	local back, bent, least = nil :: any, 0, math.huge
	-- a corner right beside the camera can make him overshoot and double back through the wall: then he takes the turn without it, whichever way keeps him clear of everything
	for skip = 0, 3 do
		local home = { { hx, hz } }
		if way then
			for i = 1, #way - 1 - skip do table.insert(home, way[i]) end
		end
		local corner = home[#home]
		local a = math.atan2(-(lx - corner[1]), -(lz - corner[2]))
		local t, n = nil :: any, 0
		table.insert(home, { 0, 0 })
		for _ = 1, 4 do
			home[#home] = { lx + math.sin(a) * ahead - math.cos(a) * 0.34, lz + math.cos(a) * ahead + math.sin(a) * 0.34 }
			t = track(home)
			n = #t.yaw
			a = t.yaw[n]
		end
		-- the last bit bends so that the foot really hits it
		local ex, ez = lx + math.sin(a) * ahead - math.cos(a) * 0.34 - t.x[n], lz + math.cos(a) * ahead + math.sin(a) * 0.34 - t.z[n]
		local bend = math.sqrt(ex * ex + ez * ez)
		local m = math.min(n - 1, math.max(28, math.ceil(bend * 14)))
		local bad = bend * 0.4
		for i = math.max(1, math.min(n - m, n - 80)), n do
			local w = ss((i - n + m) / m)
			t.x[i] += ex * w
			t.z[i] += ez * w
			local x_, z_ = t.x[i], t.z[i]
			bad += (Place.clear(x_, z_, x_, z_, 0.9) and 0 or 0.25) + (Place.clear(x_, z_, x_, z_, 0.4) and 0 or 2)
		end
		if bad < least then back, bent, least = t, bend, bad end
		if bad < 0.5 or #home < 3 then break end
		rest()
	end
	if least > 2 then -- still a shoulder in the wall somewhere: go round it
		local n = #back.x
		for i = 2, n - 1 do back.x[i], back.z[i] = Place.push(back.x[i], back.z[i], 0.75) end
		for _ = 1, 6 do
			local x_, z_ = back.x[1], back.z[1]
			for i = 2, n - 1 do
				local u, v = back.x[i], back.z[i]
				back.x[i], back.z[i] = (x_ + 2 * u + back.x[i + 1]) / 4, (z_ + 2 * v + back.z[i + 1]) / 4
				x_, z_ = u, v
			end
		end
	end
	local gone = GO + takes(out.length)
	local again = gone + NOTHING
	local time = takes(back.length)
	local landing = Beat.run.steps[Beat.run.stopFoot == 0 and 2 or 1]
	-- the camera points between where he has you and where he goes, never far off you
	local you = math.atan2(-((x + bx) / 2 - lx), -((z + bz) / 2 - lz))
	local wx, wz = along(out, math.min(out.length, 16))
	local look = you + math.clamp(wrap(math.atan2(-(wx - lx), -(wz - lz)) - you) * 0.6, -0.36, 0.36)
	return {
		x = x, z = z, yaw = yaw, bx = bx, bz = bz, lx = lx, lz = lz, look = look, score = best.score, bend = bent,
		out = out, back = back, gone = gone, again = again, stomp = again + time, done = again + time + BLUE,
		from = ((landing - time) % Beat.run.length) / Beat.run.length,
	}
end

-- u seconds after the touch: where he is, which clip he plays, how far into it, and how far round its loop that began
function Kill.at(p: Plan, u: number): (number, number, number, string, number, number?)
	if u < GO then
		return p.x, p.z, p.yaw + math.pi * ss((u - TURN) / (GO + 0.02 - TURN)), "kill", u, nil
	elseif u < p.gone then
		local t = u - GO
		local x, z, yaw = along(p.out, ran(t))
		-- from turned right round to down the hall
		-- (the further round, the longer it takes him)
		local first = wrap(p.yaw + math.pi - p.out.yaw[1])
		local over = first - wrap(yaw - p.out.yaw[1]) -- always round the same side
		return x, z, yaw + over * (1 - ss(t / math.max(0.35, math.abs(first) / 5))), "drag", t, nil
	elseif u < p.again then
		local x, z, yaw = along(p.out, p.out.length)
		return x, z, yaw + wrap(p.back.yaw[1] - yaw) * ss((u - p.gone - 0.1) / 0.7), "stand", u - p.gone, nil
	elseif u < p.stomp then
		local x, z, yaw = along(p.back, ran(u - p.again))
		return x, z, yaw, "run", u - p.again, p.from
	end
	local n = #p.back.x
	local yaw = p.back.yaw[n]
	local t = u - p.stomp
	local far = Beat.settles("halt", t, t)
	local x, z = p.back.x[n] - math.sin(yaw) * far, p.back.z[n] - math.cos(yaw) * far
	-- if the camera lay by a wall, he ends up a little beside it
	local w, px, pz = ss(t / 0.7), Place.push(x, z, Place.girth - 0.15)
	return x + (px - x) * w, z + (pz - z) * w, yaw, "halt", t, nil
end

return Kill
