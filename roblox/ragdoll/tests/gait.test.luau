-- The walk: measured joint curves, feet that stay planted, arms against legs, a limp that favours the bad leg.
local Gait = require("../src/ReplicatedStorage/Gait")

local fails = 0
local function check(c: any, msg: string)
	if not c then
		fails += 1
		print("FAIL: " .. msg)
	end
end
local function deg(x: number): number
	return x * 180 / math.pi
end

-- the curves loop smoothly and pass through their samples
for _, set in { Gait.WALK, Gait.RUN } do
	for _, name in { "hip", "knee", "ankle" } do
		local c = set[name]
		check(math.abs(Gait.sample(c, 0) - c[1]) < 1e-9, name .. " passes through its first sample")
		check(math.abs(Gait.sample(c, 0.3) - c[4]) < 1e-9, name .. " passes through its 30% sample")
		check(math.abs(Gait.sample(c, 0.999999) - Gait.sample(c, 0)) < 1e-3, name .. " loops")
		local worst = 0
		for i = 1, 999 do
			worst = math.max(worst, math.abs(Gait.sample(c, i / 1000) - Gait.sample(c, (i - 1) / 1000)))
		end
		check(worst < 0.5, name .. " has no jumps: " .. worst)
	end
end

-- run a dummy at a speed for a while; collect what it does
local function walk(speed: number, limp: string?, seconds: number?)
	local s = Gait.state(1.3)
	local frames = {}
	local t = 0
	for _ = 1, math.floor((seconds or 6) * 60) do
		Gait.advance(s, 1 / 60, speed, limp)
		t += 1 / 60
		local p = Gait.pose(s, t, { limp = limp })
		table.insert(frames, { s = table.clone(s), p = p, t = t })
	end
	return frames, s
end

-- standing still: nearly straight, breathing, weight shifting a little
do
	local frames = walk(0, nil, 8)
	local last = frames[#frames].p
	for name, a in last.joints do
		check(math.abs(a[1]) < 0.35 and math.abs(a[2]) < 0.2 and math.abs(a[3]) < 0.25, "standing: " .. name .. " near rest")
	end
	check(math.abs(last.root[2]) < 0.08, "standing: the pelvis at standing height " .. last.root[2])
	local minX, maxX = math.huge, -math.huge
	for _, f in frames do
		minX, maxX = math.min(minX, f.p.root[1]), math.max(maxX, f.p.root[1])
	end
	check(maxX - minX > 0.05, "standing: the weight shifts from leg to leg " .. (maxX - minX))
end

-- the planted foot stays put: while it's on the floor it moves back under the body at the body's speed
local function slide(speed: number): number
	local frames, s = walk(speed, nil, 4)
	local f = Gait.cadence(speed, s.run)
	local toeOff = Gait.WALK.toeOff + (Gait.RUN.toeOff - Gait.WALK.toeOff) * s.run
	local amp = s.amp
	local h0, k0 = Gait.leg(0.08, s.run, amp)
	local h1, k1 = Gait.leg(toeOff - 0.12, s.run, amp)
	local x0 = Gait.foot(h0, k0)
	local x1 = Gait.foot(h1, k1)
	local footSpeed = (x0 - x1) / ((toeOff - 0.2) / f)
	local _ = frames
	return footSpeed / speed
end
for _, v in { 3, 5.5, 8, 12 } do
	local r = slide(v)
	check(r > 0.75 and r < 1.3, ("the planted foot keeps up with the body at %.1f studs/s: %.2f"):format(v, r))
end

-- stride lengths a body this size really takes
for _, v in { 3, 5.5, 8, 13 } do
	local run = Gait.runBlend(v)
	local stride = v / Gait.cadence(v, run)
	check(stride > 2.5 and stride < 9.5, ("stride at %.1f: %.2f studs"):format(v, stride))
end

-- a walk: the swinging foot clears the floor, the body rises and falls a little, arms go against legs
do
	local frames = walk(5.5, nil, 6)
	local lowest, highest = math.huge, -math.huge
	local clear = 0
	local corr, nA, nB = 0, 0, 0
	local maxKnee = 0
	for i = 120, #frames do
		local p = frames[i].p
		local y = p.root[2]
		lowest, highest = math.min(lowest, y), math.max(highest, y)
		local _, dR = Gait.foot(p.joints.RightHip[1], -p.joints.RightKnee[1])
		local _, dL = Gait.foot(p.joints.LeftHip[1], -p.joints.LeftKnee[1])
		clear = math.max(clear, math.abs(dR - dL))
		local a, b = p.joints.RightShoulder[1], p.joints.LeftHip[1]
		corr += a * b
		nA += a * a
		nB += b * b
		maxKnee = math.max(maxKnee, -p.joints.RightKnee[1])
	end
	check(highest - lowest > 0.02 and highest - lowest < 0.3, "the body bobs a little: " .. (highest - lowest))
	check(highest <= 0.02, "the body never floats above standing height: " .. highest)
	check(clear > 0.15, "the swinging foot clears the floor by " .. clear)
	check(corr / math.sqrt(nA * nB) > 0.85, "the right arm swings with the left leg: " .. corr / math.sqrt(nA * nB))
	check(deg(maxKnee) > 45 and deg(maxKnee) < 80, "the knee bends like a walking knee: " .. deg(maxKnee))
end

-- a run: knees come up high, the body leans in and leaves the floor
do
	local frames = walk(13, nil, 4)
	local maxKnee, maxY, lean = 0, -math.huge, 0
	for i = 120, #frames do
		local p = frames[i].p
		maxKnee = math.max(maxKnee, -p.joints.RightKnee[1])
		maxY = math.max(maxY, p.root[2])
		lean = math.min(lean, p.joints.Waist[1])
	end
	check(deg(maxKnee) > 80, "running knees: " .. deg(maxKnee))
	check(deg(lean) < -8, "leaning into a run: " .. deg(lean))
	check(frames[#frames].s.run > 0.9, "it's a run at 13")
end

-- a limp on the left: short time on the bad leg, stiff knee, lean over it
do
	local frames = walk(2.8, "Left", 8)
	local badOn, goodOn = 0, 0
	local badKnee, goodKnee = 0, 0
	local lurch = 0
	for i = 120, #frames do
		local f = frames[i]
		local t = f.s.phase
		local phL = Gait.warp(t)
		local phR = phL + 0.5
		if (phL % 1) < Gait.WALK.toeOff then
			badOn += 1
		end
		if (phR % 1) < Gait.WALK.toeOff then
			goodOn += 1
		end
		badKnee = math.max(badKnee, -f.p.joints.LeftKnee[1])
		goodKnee = math.max(goodKnee, -f.p.joints.RightKnee[1])
		lurch = math.max(lurch, f.p.joints.Waist[3])
	end
	check(badOn < goodOn * 0.75, ("the bad leg is on the floor less: %d vs %d frames"):format(badOn, goodOn))
	check(badKnee < goodKnee * 0.6, ("the bad knee stays stiff: %.0f vs %.0f deg"):format(deg(badKnee), deg(goodKnee)))
	check(deg(lurch) > 6, "it leans over the bad leg: " .. deg(lurch))
end

-- stepping back: the stride runs backwards, and the planted foot goes forward under the body as fast as the body goes back
do
	local s = Gait.state(0.4)
	local forward, down = 0, 0
	local last: { number }? = nil
	for i = 1, 240 do
		Gait.advance(s, 1 / 60, 5, nil, true)
		local p = Gait.pose(s, i / 60)
		local x, y = Gait.foot(p.joints.RightHip[1], -p.joints.RightKnee[1])
		local _, other = Gait.foot(p.joints.LeftHip[1], -p.joints.LeftKnee[1])
		if last and i > 90 and y > other + 0.02 and last[2] > other then
			forward += x - last[1]
			down += 1 / 60
		end
		last = { x, y }
	end
	check(s.run < 0.01, "nobody runs backwards")
	check(down > 0.5 and forward / down / 5 > 0.7 and forward / down / 5 < 1.35, ("the planted foot keeps up going back: %.2f"):format(forward / down / 5))
end

-- nothing breaks at odd speeds
for _, v in { 0, 0.2, 1, 30, 60 } do
	local frames = walk(v, nil, 1)
	local p = frames[#frames].p
	for name, a in p.joints do
		check(a[1] == a[1] and a[2] == a[2] and a[3] == a[3], "no NaN in " .. name .. " at " .. v)
	end
end

print(if fails == 0 then "ALL PASSED" else fails .. " FAILED")
