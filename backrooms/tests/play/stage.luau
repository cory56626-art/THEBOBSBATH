-- films him for a video: his real movement, sound and body code, with somebody else deciding where he goes.  stage.luau OUT.json [FPS]
local process, serde, fs = require("@lune/process"), require("@lune/serde"), require("@lune/fs")
local V, CF = require("@lune/roblox").Vector3, require("@lune/roblox").CFrame
local e = require("./world")(process.env.PLACE or "game.rbxl")
local RS, SSS = e.game:GetService("ReplicatedStorage"), e.game:GetService("ServerScriptService")
local Him, Ears = e:require(e.client.Him, "client"), e:require(e.client.Ears, "client")
local Place, Beat = e:require(RS.Shared.Place, "client"), e:require(RS.Shared.Beat, "client")
local Brain = e:require(SSS.Server.Brain, "server")
local FPS = tonumber(process.args[2] or "60")
local bones, names = {}, {}
for _, b in e.unwrap(e.workspace):FindFirstChild("Remainder"):GetDescendants() do if b:IsA("Bone") then table.insert(names, b.Name) table.insert(bones, b) end end
local function R4(x) return math.floor(x * 10000 + 0.5) / 10000 end
local shots, clock, count = {}, e.now + 50, 10000
local rnd = { NextNumber = function(_, a, b) return a + (b - a) * math.random() end, NextInteger = function(_, a, b) return math.random(a, b) end }

-- where he goes in a shot: every 60th of a second { x, z, yaw, mode, since, from, count }
local function play(way, plan, seconds, yaw)
	local b = Brain.new(way[1][1], way[1][2], yaw or Brain.toward(way[2][1] - way[1][1], way[2][2] - way[1][2]), clock, rnd)
	b.way, b.step, b.count = way, 2, count
	local out, k, stop = {}, 1, nil
	b:enter(plan[1][2], clock, "", plan[1][3], 1)
	for i = 1, math.floor((seconds + 0.6) * 60) do
		local now = clock + i / 60
		if plan[k + 1] and now >= clock + plan[k + 1][1] then
			stop = stop or now
			if (plan[k + 1][2] == "halt" or plan[k + 1][2] == "rest") and stop == now then stop = b.since + Beat.nextStop(b.mode, now - b.since, b.from) end
			if now >= stop then k += 1 if plan[k][2] == "halt" or plan[k][2] == "rest" then b:enter(plan[k][2], stop, "") else b:gait(plan[k][2], now, "") end stop = nil end
		end
		if b.mode == "halt" or b.mode == "rest" then
			local far = Beat.settles(b.mode, now - b.since, 1 / 60)
			b.x, b.z = b.x - math.sin(b.yaw) * far, b.z - math.cos(b.yaw) * far
		else b:go(b.mode, now, 1 / 60, math.rad(b.mode == "run" and 145 or b.mode == "prowl" and 200 or 90), b.mode == "run" and 0.1 or 0.2) end
		table.insert(out, { x = b.x, z = b.z, yaw = b.yaw, mode = b.mode, since = b.since, from = b.from, count = b.count })
	end
	count = b.count + 5
	return out
end

-- films it.  look(t, him): the camera.  skip: seconds before the picture starts
local function film(name, moves, seconds, look, skip, target)
	local first = moves[1]
	local last = -1
	local frames = {}
	Him.now = { mode = first.mode, since = first.since, who = 0, x = first.x, z = first.z, yaw = first.yaw, count = first.count, from = first.from }
	for i = 1, math.floor(seconds * 60) do
		local now = clock + i / 60
		e.now = now
		local m = moves[i]
		if m.count ~= last then
			last = m.count
			if i > 1 then Him.did({ mode = m.mode, since = m.since, from = m.from, count = m.count, who = 0, x = m.x, z = m.z, yaw = m.yaw }) end
		end
		if i % 3 == 0 then
			local p = buffer.create(20)
			buffer.writef64(p, 0, now) buffer.writef32(p, 8, m.x) buffer.writef32(p, 12, m.z) buffer.writef32(p, 16, m.yaw)
			Him.where(p)
		end
		local t = i / 60 - (skip or 0)
		local h = Him.root.Position
		local cam = look(t, moves[math.max(1, i - 6)], i)
		Him.step(now, 1 / 60, target and cam.Position or nil)
		if Him.time > first.since then Ears.step(1 / 60, cam.Position, h.X, h.Z, Him.playing, Him.age, Him.from) end -- he is shown a moment late, so his sound starts with him
		if t > 0 then
			local s, snd = Ears.state(), {}
			for _, k in { "run", "walk", "prowl", "scream" } do local q = s[k] snd[k] = { q.IsPlaying and R4(q.Volume) or 0, R4(q.TimePosition) } end
			if s.last then local q = s.last snd[q.Name == "Tread" and "tread" or "slam"] = { q.IsPlaying and R4(q.Volume) or 0, R4(q.TimePosition) } end
			snd.eq = { R4(s.eq.LowGain), R4(s.eq.MidGain), R4(s.eq.HighGain) }
			local row = {}
			for _, b in bones do for _, x in { e.GET.Attachment.WorldCFrame(b):GetComponents() } do table.insert(row, R4(x)) end end
			table.insert(frames, { bones = row, cam = { cam:GetComponents() }, snd = snd })
		end
	end
	clock += seconds + 5
	table.insert(shots, { name = name, frames = frames })
	print(name, #frames, "frames")
end
local function at(x, y, z, tx, ty, tz) -- (Lune's own CFrame.lookAt looks the wrong way)
	local dx, dy, dz = tx - x, ty - y, tz - z
	return CF.new(x, y, z) * CF.Angles(0, math.atan2(-dx, -dz), 0) * CF.Angles(math.atan2(dy, math.sqrt(dx * dx + dz * dz)), 0, 0)
end
-- a camera held by somebody: it follows, a little late
local function hand(x, y, z, high, slow)
	local px, pz
	return function(t, m)
		local tx, tz = m.x, m.z
		if not px then px, pz = tx, tz end
		px += (tx - px) * (slow or 0.09) pz += (tz - pz) * (slow or 0.09)
		local s = math.sin
		return at(x + 0.03 * s(t * 1.3), y + 0.03 * s(t * 1.9), z, px + 0.05 * s(t * 0.9), high + 0.04 * s(t * 1.1), pz)
	end
end
-- the best place to stand for a stretch of his way: he comes at you, close, in plain sight, out of nowhere
local function spot(moves, a, b, hidden, near, far)
	local best, pick = -1e9, nil
	for x = 3, 164, 2 do for z = 3, 141, 2 do
		local px, pz = Place.push(x, z, 1.2)
		if math.abs(px - x) + math.abs(pz - z) < 0.1 then
			local seen, front, close, n, least = 0, 0, 0, 0, 99
			for i = a, b, 6 do
				local m = moves[i]
				local dx, dz = x - m.x, z - m.z
				local d = math.sqrt(dx * dx + dz * dz)
				n += 1 least = math.min(least, d)
				if Place.clear(x, z, m.x, m.z, 0.3) then seen += 1 front += (dx * -math.sin(m.yaw) + dz * -math.cos(m.yaw)) / d close += math.clamp(1 - math.abs(d - 11) / 12, 0, 1) end
			end
			local hid = 0
			for i = 1, hidden, 6 do if not Place.clear(x, z, moves[i].x, moves[i].z) then hid += 1 end end
			if least > near and least < far and seen / n > 0.6 then
				local v = seen / n * 3 + front / n * 2.2 + close / n * 2 + (hidden > 0 and hid / math.ceil(hidden / 6) * 2 or 0)
				if v > best then best, pick = v, { x, z } end
			end
		end
	end end
	return pick, best
end

math.randomseed(5)
-- 1: he walks up to you and past you
local m = play({ { 77.4, 60 }, { 77.4, 30 }, { 77.4, 2 } }, { { 0, "walk" } }, 9)
film("walk", m, 8.2, hand(80.2, 4.7, 41.5, 5.4, 0.1), 1.2)

-- a way with corners for him, looked for among all of them
local function corners(kind, seconds, hidden, near, far, tries)
	local best, keep = -1e9, nil
	for _ = 1, tries do
		local p = Place.spot(math.random(0, Place.squares - 1), math.random(0, Place.squares - 1))
		local list = Place.around(p[1], p[2], 20, 130)
		local q = list[math.random(#list)]
		local w = Place.way(p[1], p[2], q[1], q[2])
		if w and #w >= 3 then
			table.insert(w, 1, { p[1], p[2] })
			local c0 = count
			local mv = play(w, { { 0, kind } }, seconds)
			count = c0
			local turn, gone = 0, math.sqrt((mv[#mv].x - mv[1].x) ^ 2 + (mv[#mv].z - mv[1].z) ^ 2)
			for i = 2, #mv do turn += math.abs(Brain.wrap(mv[i].yaw - mv[i - 1].yaw)) end
			local stuck = math.sqrt((mv[#mv].x - mv[#mv - 30].x) ^ 2 + (mv[#mv].z - mv[#mv - 30].z) ^ 2) < 3
			if not stuck and turn > 1.2 and turn < 4.2 then
				local s, v = spot(mv, hidden + 12, math.floor(seconds * 60), hidden, near, far)
				if s and v + math.min(turn, 2.6) * 0.8 > best then best = v + math.min(turn, 2.6) * 0.8 keep = { mv, s } end
			end
		end
	end
	return keep[1], keep[2]
end
-- 2: he comes round a corner looking for you, right past where you stand
local c, s = corners("prowl", 5, 60, 3.2, 6, 60)
count += 10
film("creep", c, 4.9, hand(s[1], 4.6, s[2], 4.2, 0.12), 0.3)
-- 3: running from him, looking back
m = play({ { 78, 128 }, { 78, 60 }, { 78, -40 } }, { { 0, "run" } }, 5)
film("run", m, 4.72, function(t, him)
	local gap = 25 - 21.4 * math.clamp(t / 4.4, 0, 1) ^ 0.9
	local s_ = math.sin
	return at(78.5 + 0.25 * s_(t * 5), 4.6 + 0.12 * s_(t * 17), him.z - gap, 78 + 0.2 * s_(t * 3), 4.9 + 0.1 * s_(t * 11), him.z)
end, 0.3, true)
-- 4: corners at full speed
c, s = corners("run", 4.2, 24, 3.6, 12, 90)
count += 10
film("corner", c, 4.1, hand(s[1], 4.6, s[2], 4.6, 0.2), 0.3)
-- 5: he loses you: stops dead, everything on him swings on, and he looks round
m = play({ { 78, 128 }, { 78, 60 }, { 78, -20 } }, { { 0, "run" }, { 1.6, "halt" } }, 8)
local stopZ = m[#m].z
film("stop", m, 7.2, hand(79.6, 4.6, stopZ - 11, 4.9, 0.16), 0.3)
fs.writeFile(process.args[1], serde.encode("json", { names = names, shots = shots }))
