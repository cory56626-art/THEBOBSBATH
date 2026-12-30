--!strict
--!native
-- Remainder on your screen: where he is right now, how he stands, and which way his head is turned.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Clip = require(Shared:WaitForChild("Clip"))
local Beat = require(Shared:WaitForChild("Beat"))
local Kill = require(Shared:WaitForChild("Kill"))
local Look = require(Shared:WaitForChild("Look"))
local Loose = require(script.Parent:WaitForChild("Loose"))

local Him = {}
local LATE = 0.1 -- everything about him is shown this long after it happens, so there is always a next position to move toward
local FADE = { walk = 0.55, run = 0.32, prowl = 0.5, rest = 0.16, stand = 0.6, halt = 0.12, kill = 0.13, drag = 0.22 }
local N = #Clip.bones
local names = Clip.bones

local model: Model, root: BasePart
local bones: { Bone } = table.create(N)
local parent: { number } = table.create(N)
local rest: { CFrame } = table.create(N)
local chain: { number } = {} -- hips to head
local arm: { number } = {} -- hips to the right palm
local k_ = 0
local HEAD = 0
local INDEX: { [string]: number } = {}
local faceLocal = Vector3.zAxis

Him.now = { mode = "stand", since = 0, who = 0, turn = 0, x = 0, z = 0, yaw = 0, count = 0 } :: any
Him.time = 0
Him.root = CFrame.new()
Him.head = Vector3.new(0, 8, 0)
Him.mine = nil :: any -- set while he has you: { since, x, z, yaw }
Him.plan = nil :: any -- how this kill goes (Kill), while there is one
Him.hand = CFrame.new() -- the hand he drags you with
Him.playing = "stand" -- what his body does, and since when: during a kill that is more than one thing
Him.age, Him.from = 0, nil :: number?

local waiting: { any } = {}
local trail: { { number } } = {}
local before = nil :: any
local frozen = table.create(N, CFrame.new())
local shown = table.create(N, CFrame.new())
local a, b = table.create(N, CFrame.new()), table.create(N, CFrame.new())
local useFrozen = false
local turned = 0 -- when what he does now began
local look = Vector3.zero -- how far his head is turned to you, as an arrow (so from left to right it goes past the front, never past his back)
local standing = 1
local gaze = 0 -- how far round he looks while he searches
local grabbing = 0 -- how far the long hand is out for you: 0 the way he always runs, 1 at your face
local FAR, CLOSE = 26, 9 -- studs from you where that begins, and where it is all the way
local face = Vector3.zero -- where your face is, or was
local SHOULDER, ELBOW = { { "RightUpperArm", 1 } }, { { "RightForearm", 1 } }
-- which parts turn with his head, and how much of the way they have gone by then
local ALONE = { { "Head", 1 } }
local MOVING = { { "Chest", 0.2 }, { "Neck", 0.55 }, { "Head", 1 } }
local STANDING = { { "Waist", 0.24 }, { "Chest", 0.52 }, { "Neck", 0.8 }, { "Head", 1 } } -- he has no face: his shoulders have to show which way he looks

function Him.load(from: Model)
	model = from
	root = model:FindFirstChild("RootPart", true) :: BasePart
	root.Anchored = true
	root.Transparency = 1
	local at: { [string]: number } = {}
	for i, n in names do at[n] = i end
	for i, n in names do
		local bone = root:FindFirstChild(n, true) :: Bone
		bones[i] = bone
		rest[i] = bone.CFrame
		parent[i] = at[(bone.Parent :: Instance).Name] or 0
	end
	HEAD, INDEX = at.Head, at
	k_ = at.RightPalm
	while k_ ~= 0 do
		table.insert(arm, 1, k_)
		k_ = parent[k_]
	end
	local k = HEAD
	while k ~= 0 do
		table.insert(chain, 1, k)
		k = parent[k]
	end
	-- at rest he looks straight ahead; remember which way that is for the head bone itself
	local w = (root:FindFirstChild("Root") :: Bone).CFrame
	for _, i in chain do w *= rest[i] end
	faceLocal = w:VectorToObjectSpace(Vector3.new(0, 0, -1))
	Him.base = (root:FindFirstChild("Root") :: Bone).CFrame
	Loose.load(names, rest, parent, Him.base)
	for _, n in { "run", "prowl", "walk", "rest", "stand", "halt", "kill", "drag" } do Clip.load(n) end
	model.Parent = workspace
end
Him.base = CFrame.new()

function Him.where(packet: buffer)
	local t = buffer.readf64(packet, 0)
	local last = trail[#trail]
	if last and t <= last[1] then return end
	local x, z = buffer.readf32(packet, 8), buffer.readf32(packet, 12)
	if last and (x - last[2]) ^ 2 + (z - last[3]) ^ 2 > 20 * 20 then table.clear(trail) end -- he is somewhere else now (Roam): no flying there
	table.insert(trail, { t, x, z, buffer.readf32(packet, 16) })
	if #trail > 40 then table.remove(trail, 1) end
end

function Him.did(info: any)
	if info.count <= Him.now.count then return end
	table.insert(waiting, info)
end

local function begin(info: any)
	before = { mode = Him.now.mode, since = Him.now.since, from = Him.now.from }
	Him.now = info
end

local function wrap(x: number): number
	return (x + math.pi) % (2 * math.pi) - math.pi
end

-- where the server had him at this moment
local function place(t: number): CFrame
	local n = #trail
	if n == 0 then return CFrame.new(Him.now.x, 0, Him.now.z) * CFrame.Angles(0, Him.now.yaw, 0) end
	local i = n
	while i > 1 and trail[i][1] > t do i -= 1 end
	local p, q = trail[i], trail[math.min(i + 1, n)]
	local w = q[1] > p[1] and (t - p[1]) / (q[1] - p[1]) or 0
	if i == n and n > 1 then
		-- the net is late: carry on the way he was going, for a moment
		p, q = trail[n - 1], trail[n]
		w = math.min((t - p[1]) / math.max(0.001, q[1] - p[1]), 1 + 0.15 / math.max(0.02, q[1] - p[1]))
	end
	w = math.max(0, w)
	if w <= 1 and i > 1 and i < n then
		-- a curve through the places he was, not a line from one to the next: he comes round a corner in one sweep
		local o, r = trail[i - 1], trail[math.min(i + 2, n)]
		local h = q[1] - p[1]
		local u, v = h / math.max(h, q[1] - o[1]), h / math.max(h, r[1] - p[1])
		local w2, w3 = w * w, w * w * w
		local B, C, D = 3 * w2 - 2 * w3, w3 - 2 * w2 + w, w3 - w2
		local function curve(k: number, turns: boolean): number
			local a, b, c = p[k] - o[k], q[k] - p[k], r[k] - q[k]
			if turns then a, b, c = wrap(a), wrap(b), wrap(c) end
			return p[k] + b * B + (a + b) * u * C + (b + c) * v * D
		end
		return CFrame.new(curve(2, false), 0, curve(3, false)) * CFrame.Angles(0, curve(4, true), 0)
	end
	return CFrame.new(p[2] + (q[2] - p[2]) * w, 0, p[3] + (q[3] - p[3]) * w) * CFrame.Angles(0, p[4] + wrap(q[4] - p[4]) * w, 0)
end

-- where he is during a kill.  He slides the last bit out of his run
local function ending(plan: any, u: number): (CFrame, string, number, number?)
	local x, z, yaw, clip, t, from = Kill.at(plan, u)
	local left = 0
	if clip == "kill" then
		local c = Clip.load("kill")
		left = c.dist[#c.dist] - Clip.travelled("kill", t)
	end
	return CFrame.new(x, 0, z) * CFrame.Angles(0, yaw, 0) * CFrame.new(0, 0, left), clip, t, from
end

-- works out how this kill goes, a little at a time.  Until it has (a quarter of a second), only its beginning is needed, and that is always the same
local planned = nil :: any
local function planFor(at: any): any
	if not planned or planned.x ~= at.x or planned.z ~= at.z or planned.yaw ~= at.yaw then
		local p = { x = at.x, z = at.z, yaw = at.yaw, bx = at.x - math.sin(at.yaw) * Kill.BODY, bz = at.z - math.cos(at.yaw) * Kill.BODY } :: any
		planned = p
		task.spawn(function()
			local ready = Kill.plan(at.x, at.z, at.yaw, function() task.wait() end)
			for k, v in ready do p[k] = v end
		end)
	end
	return planned
end

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local handover = CFrame.new()
local lastRoot = CFrame.new()

-- once a frame.  target: who he is looking at, if anybody
function Him.step(serverNow: number, dt: number, target: Vector3?)
	local t = serverNow - LATE
	Him.time = t
	while waiting[1] and waiting[1].since <= t do
		local info = table.remove(waiting, 1)
		if info.count > Him.now.count and (#waiting == 0 or info.mode == "catch" or t - info.since < 1) then
			if before and t - Him.now.since < (FADE[Him.playing] or 0.3) then
				useFrozen = true
				for i = 1, N do frozen[i] = shown[i] end
			else
				useFrozen = false
			end
			handover = lastRoot
			begin(info)
		end
	end
	local now = Him.now
	local mode, since = now.mode, now.since
	if Him.mine then mode, since = "catch", Him.mine.since end
	local age = math.max(0, t - since)

	-- where, and what his body does
	local cf: CFrame
	local clip, at, from = mode, age, now.from
	if mode == "catch" then
		Him.plan = planFor(Him.mine or now)
		cf, clip, at, from = ending(Him.plan, Him.plan.stomp and age or math.min(age, Kill.TURN - 0.05))
		if age < 0.16 then cf = handover:Lerp(cf, ease(age / 0.16)) end
	else
		Him.plan = nil
		cf = place(t)
	end
	lastRoot = cf
	Him.root = cf

	-- how
	if clip ~= Him.playing and mode == "catch" and age > 0.2 then
		-- from one part of the kill to the next
		for i = 1, N do frozen[i] = shown[i] end
		useFrozen, turned = true, t - at
	elseif mode ~= "catch" or age <= 0.2 then
		turned = since
	end
	Him.playing, Him.age, Him.from = clip, at, from
	Clip.mode(clip, at, Beat, a, from)
	local fade = FADE[clip] or 0.3
	local w = before and ease((t - turned) / fade) or 1
	if w < 1 then
		if useFrozen or Him.mine then
			for i = 1, N do a[i] = frozen[i]:Lerp(a[i], w) end
		else
			Clip.mode(before.mode, math.max(0, t - before.since), Beat, b, before.from)
			for i = 1, N do a[i] = b[i]:Lerp(a[i], w) end
		end
	end
	for i = 1, N do shown[i] = a[i] end

	-- his head stays on you; and while he has nobody, it goes round looking, and where it points is what he can see
	local function upTo(last: number, line: { number }?): CFrame
		local at = cf * Him.base
		for _, i in line or chain do
			at = at * rest[i] * a[i]
			if i == last then break end
		end
		return at
	end
	local head = upTo(HEAD)
	local want = Vector3.zero
	local fast = mode == "run"
	if mode == "catch" then
		-- in the middle of it, he finds the camera
		local p = Him.plan
		target = p.stomp and age > 2.6 and age < Kill.TURN - 0.05 and Vector3.new(p.lx, Kill.LENS, p.lz) or nil
		fast = target ~= nil
	end
	if target and (mode == "run" or mode == "stand" or mode == "rest" or mode == "catch") then
		local dir = target - head.Position
		if dir.Magnitude > 0.5 then
			local from, to = head:VectorToWorldSpace(faceLocal).Unit, dir.Unit
			local axis = from:Cross(to)
			local angle = math.acos(math.clamp(from:Dot(to), -1, 1))
			if axis.Magnitude > 1e-4 then want = cf:VectorToObjectSpace(axis.Unit) * math.min(angle, math.rad(100)) end
		end
	end
	look += (want - look) * (1 - math.exp(-dt * (fast and 9 or 4.5)))
	local round = 0
	if not target and mode ~= "catch" and mode ~= "run" then round = Look.at(mode, age, now.count) end
	gaze += (round - gaze) * (1 - math.exp(-dt * (round ~= 0 and 16 or 7)))
	-- the rest of him goes some of the way: it is his whole top that turns, not a head on a stick
	local function swing(axis: Vector3, angle: number, with: { any }, line: { number }?)
		local done = 0
		for _, s in with do
			local i = INDEX[s[1]]
			local r = upTo(i, line).Rotation
			a[i] = a[i] * (r:Inverse() * CFrame.fromAxisAngle(axis, angle * (s[2] - done)) * r)
			done = s[2]
		end
	end
	standing += ((mode == "halt" or mode == "rest" or mode == "stand") and 1 or -1) * dt / 0.4
	standing = math.clamp(standing, 0, 1)
	if math.abs(gaze) > 1e-3 then
		if standing > 0 then swing(Vector3.yAxis, gaze * standing, STANDING) end
		if standing < 1 then swing(Vector3.yAxis, gaze * (1 - standing), MOVING) end
	end
	local angle = look.Magnitude
	if angle > 1e-3 then swing(cf:VectorToWorldSpace(look / angle), angle, mode == "catch" and ALONE or MOVING) end

	-- the closer he gets, the more that long hand comes for your face
	local out = 0
	if target and mode == "run" then
		out = ease((FAR - (Vector3.new(target.X, 0, target.Z) - Vector3.new(cf.X, 0, cf.Z)).Magnitude) / (FAR - CLOSE))
		face = target + cf.RightVector * 0.8 - Vector3.yAxis * 0.4 -- just past your cheek: right in front of the camera you would see nothing but black
	end
	grabbing += (out - grabbing) * (1 - math.exp(-dt * 6))
	if grabbing > 1e-3 and mode ~= "catch" then
		for _, joint in { { SHOULDER, 0.85 }, { ELBOW, 0.6 } } do
			local with = joint[1] :: any
			local at = upTo(INDEX[with[1][1]], arm).Position
			local from, to = (upTo(INDEX.RightPalm, arm).Position - at).Unit, (face - at).Unit
			local axis = from:Cross(to)
			if axis.Magnitude > 1e-3 then swing(axis.Unit, math.min(math.acos(math.clamp(from:Dot(to), -1, 1)), 1.4) * grabbing * (joint[2] :: number), with, arm) end
		end
	end

	Loose.step(dt, cf, a, mode == "catch", mode == "catch" and clip == "drag")
	Him.head = upTo(HEAD).Position

	local palm = cf * Him.base
	for _, i in arm do palm = palm * rest[i] * a[i] end
	Him.hand = palm

	root.CFrame = cf
	for i = 1, N do bones[i].Transform = a[i] end
end

-- he has reached you: from here on your own screen runs the show
function Him.take(at: any)
	useFrozen = true
	for i = 1, N do frozen[i] = shown[i] end
	before = before or { mode = "run", since = 0 }
	handover = lastRoot
	Him.mine = at
	planFor(at)
end
function Him.release()
	Him.mine = nil
end

Him.LATE = LATE
return Him
