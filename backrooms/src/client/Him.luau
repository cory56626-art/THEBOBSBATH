--!strict
--!native
-- Remainder on your screen: where he is right now, how he stands, and which way his head is turned.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Clip = require(Shared:WaitForChild("Clip"))
local Beat = require(Shared:WaitForChild("Beat"))
local Kill = require(Shared:WaitForChild("Kill"))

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
local look = CFrame.new()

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
	HEAD = at.Head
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
	for _, n in { "run", "prowl", "walk", "rest", "stand", "halt", "kill", "drag" } do Clip.load(n) end
	model.Parent = workspace
end
Him.base = CFrame.new()

function Him.where(packet: buffer)
	local t = buffer.readf64(packet, 0)
	local last = trail[#trail]
	if last and t <= last[1] then return end
	table.insert(trail, { t, buffer.readf32(packet, 8), buffer.readf32(packet, 12), buffer.readf32(packet, 16) })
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

	-- his head stays on you
	local neck = cf * Him.base
	for k = 1, #chain - 1 do neck = neck * rest[chain[k]] * a[chain[k]] end
	local headAt = neck * rest[HEAD]
	local head = headAt * a[HEAD]
	Him.head = head.Position
	local want = CFrame.new()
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
			if axis.Magnitude > 1e-4 then want = CFrame.fromAxisAngle(cf:VectorToObjectSpace(axis.Unit), math.min(angle, math.rad(100))) end
		end
	end
	look = look:Lerp(want, 1 - math.exp(-dt * (fast and 9 or 4.5)))
	local turned = cf.Rotation * look * cf.Rotation:Inverse()
	local newHead = CFrame.new(head.Position) * turned * head.Rotation
	a[HEAD] = headAt:Inverse() * newHead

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
