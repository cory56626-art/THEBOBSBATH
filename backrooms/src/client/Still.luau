--!strict
--!native
-- The Still Life on your screen: where he is right now, what he looks like, and what you hear of him.
-- While he only stands there it is you he looks at, on everybody's screen: each of you sees him smiling at nobody but you
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Body = require(Shared:WaitForChild("Still"))
local Grip = require(Shared:WaitForChild("Grip"))
local Place = require(Shared:WaitForChild("Place"))
local Office = require(Shared:WaitForChild("Office"))
local Client = script.Parent
local Howl = require(Client:WaitForChild("Howl"))
local Eyes = require(Client:WaitForChild("Eyes"))

local Still = { mode = "stand", since = 0, who = 0, x = 0, z = 0, far = math.huge, time = 0, head = Vector3.zero, plan = nil :: any, scream = 0, speed = 0, yaw = 0 }
local LATE = 0.1 -- shown this long after it happens, like the others
Still.LATE = LATE
local SEEN = 420 -- studs: further off than that nobody sees him, and his body rests
local LOOK, HOLD = math.rad(4.2), 0.55 -- so near the middle of the picture he has to be, and for so long, before he knows that you are looking at him
local CLOSE = 0.5 -- and so far in the lens has to be (Zoom)
local ss = Body.ss

local root: BasePart
local N = #Body.bones
local bones: { Bone } = table.create(N)
local out, shown = table.create(N, CFrame.identity), table.create(N, CFrame.identity)
local look = Body.look()
local trail: { { number } } = {}
local waiting: { any } = {}
local now_: any = { mode = "stand", since = 0, who = 0, from = 0, x = 0, z = 0, yaw = 0, count = -1, at = nil }
local mine: any = nil -- while he has you: { at, since }
local fading, FADE, UP = math.huge, 0.28, 0.85 -- seconds since he began to do something else, how long he takes to get into it, and how long to get up from the floor again
local faded, slow = 1, FADE -- how far he had got a frame ago
local clip: number? = nil -- studs he has come since he set off from standing there
local was: { number }? = nil
local foot = 0
local since = -99 -- when he began to scream
local lamp: PointLight
local stared = 0
local after: CFrame? = nil -- where he was when he got hold of somebody

local TIE = { Body.id.TieOne, Body.id.TieTwo, Body.id.TieThree, Body.id.TieFour }
local loose: { CFrame }, tied = {}, math.huge

local function wrap(a: number): number return (a + math.pi) % (2 * math.pi) - math.pi end

function Still.load(body: Model): { Instance }
	Body.load()
	root = body:FindFirstChild("RootPart", true) :: BasePart
	root.Anchored, root.Transparency = true, 1
	for i, n in Body.bones do bones[i] = root:FindFirstChild(n, true) :: Bone end
	body.Parent = workspace
	-- the little lamp on your camcorder: while he holds you up to his face, that is what you see it by
	local at = Instance.new("Attachment")
	at.Name = "Camcorder"
	at.Parent = workspace.Terrain
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness, l.Shadows, l.Enabled = Color3.fromRGB(255, 240, 214), 13, 0, false, false
	l.Parent = at
	lamp = l
	return Howl.load(root)
end

function Still.where(packet: buffer)
	local t = buffer.readf64(packet, 0)
	local last = trail[#trail]
	if last and t <= last[1] then return end
	table.insert(trail, { t, buffer.readf32(packet, 8), buffer.readf32(packet, 12), buffer.readf32(packet, 16) })
	if #trail > 40 then table.remove(trail, 1) end
end
function Still.did(info: any)
	if info.count > now_.count then table.insert(waiting, info) end
end
function Still.after(id: number): boolean return now_.who == id and now_.mode == "run" end
Still.now = function(): any return now_ end

-- where he was at that moment
local function place(t: number): (number, number, number)
	local n = #trail
	if n == 0 or now_.mode == "stand" then return now_.x, now_.z, now_.yaw end
	local i = n
	while i > 1 and trail[i][1] > t do i -= 1 end
	local p, q = trail[i], trail[math.min(i + 1, n)]
	if t < p[1] then return p[2], p[3], p[4] end
	local w = q[1] > p[1] and (t - p[1]) / (q[1] - p[1]) or 0
	if i == n and n > 1 then
		-- the net is late: carry on the way he was going, for a moment
		p, q = trail[n - 1], trail[n]
		w = math.min((t - p[1]) / math.max(0.001, q[1] - p[1]), 1 + 0.15 / math.max(0.02, q[1] - p[1]))
	elseif i > 1 and i < n then
		-- a curve through the places he was
		local o, r = trail[i - 1], trail[math.min(i + 2, n)]
		local h = q[1] - p[1]
		local u, v = h / math.max(h, q[1] - o[1]), h / math.max(h, r[1] - p[1])
		local w2, w3 = w * w, w * w * w
		local function curve(k: number, turns: boolean): number
			local a, b, c = p[k] - o[k], q[k] - p[k], r[k] - q[k]
			if turns then a, b, c = wrap(a), wrap(b), wrap(c) end
			return p[k] + b * (3 * w2 - 2 * w3) + (a + b) * u * (w3 - 2 * w2 + w) + (b + c) * v * (w3 - w2)
		end
		return curve(2, false), curve(3, false), curve(4, true)
	end
	return p[2] + (q[2] - p[2]) * w, p[3] + (q[3] - p[3]) * w, p[4] + wrap(q[4] - p[4]) * w
end
local function freeze()
	fading, faded, slow = 0, 0, FADE
end
local function begin(info: any)
	local before = now_
	now_ = info
	Still.mode, Still.since, Still.who = info.mode, info.since, info.who
	if info.mode == "stand" then
		table.clear(trail)
		was, clip, foot = nil, nil, 0
		-- he is somewhere else now
		if (info.x - before.x) ^ 2 + (info.z - before.z) ^ 2 > 1 then fading = math.huge else freeze() end
	elseif info.mode == "run" and before.mode == "stand" and (info.from or 0) <= 0.01 and Still.time - info.since < 1 then
		clip, was, foot = 0, nil, math.floor(Body.phase(0) * 2)
		table.clear(trail)
		table.insert(trail, { info.since, info.x, info.z, info.yaw })
		look.v, look.ph, look.go = Body.WALK, Body.phase(0), 0
	else
		clip = nil
		if before.mode == "catch" then
			table.clear(trail)
			was = nil
		end
		freeze()
		if before.mode == "catch" then slow = UP end
	end
end
-- how long he has been walking when he has come that far
local function when(d: number): number
	local a, b = 0, Body.WAKE
	for _ = 1, 14 do
		local m = (a + b) / 2
		if Body.dist(m) < d then a = m else b = m end
	end
	return (a + b) / 2
end

-- once a frame.  ear: your eyes.  target: who he is after, if anybody is
function Still.step(serverNow: number, dt: number, ear: Vector3, target: Vector3?)
	local t = serverNow - LATE
	Still.time = t
	while waiting[1] and waiting[1].since <= t do
		local info = table.remove(waiting, 1)
		if info.count > now_.count then begin(info) end
	end
	local mode, age = now_.mode, t - now_.since
	local cf: CFrame
	local jaw, grab, yaw, pitch = 0, 0, 0, 0
	local scream, held = 0, false
	local plan = mine and mine.at or mode == "catch" and now_.at or nil
	Still.plan = plan
	fading += dt
	if plan then
		-- he has somebody
		local u = mine and serverNow - mine.since or age
		if not after then
			after = CFrame.new(Still.x, 0, Still.z) * CFrame.Angles(0, Still.yaw, 0)
			freeze()
		end
		cf = Body.root(plan, u)
		if u < 0.2 then cf = (after :: CFrame):Lerp(cf, ss(u / 0.2)) end
		Body.ending(u, out)
		held = mine ~= nil
		scream = u < Grip.OFF and ss((u - 0.1) / 0.1) * (1 - 0.8 * ss((u - Grip.SLAM) / 0.04) * (1 - ss((u - Grip.SLAM - 0.35) / 0.35))) or 0
		if now_.mode == "catch" and not mine and u > Grip.OFF then scream = 0 end
		clip, was, Still.speed = nil, nil, 0
		look.go, look.v, look.ph = 0, Body.WALK, 0.3
		local function shock(at: number, hard: number) if u >= at and u - dt < at then Eyes.kick(hard * math.clamp(14 / math.max(8, Still.far), 0, 1.6)) Howl.land(14) end end
		shock(Grip.SLAM, 3.4)
	else
		after = nil
		local x, z, face = place(t)
		cf = CFrame.new(x, 0, z) * CFrame.Angles(0, face, 0)
		local moved = was and math.sqrt((x - was[1]) ^ 2 + (z - was[2]) ^ 2) or 0
		if moved > 12 then moved = 0 end
		was = { x, z }
		local v = dt > 0 and moved / dt or 0
		Still.speed += (v - Still.speed) * (1 - math.exp(-dt * 14))
		look.t = serverNow % 1000
		if clip then
			clip += moved
			local u = when(clip)
			look.u, look.go, look.v, look.ph = u, 1, math.max(Body.WALK, Body.speed(u)), Body.phase(u)
			if u >= Body.WAKE - 0.01 then
				clip = nil
				-- his tie doesn't hang quite the same in the one and the other
				for k, i in TIE do loose[k] = out[i] end
				tied = 0
			end
		end
		if not clip then
			look.u = nil
			local going = Still.speed > 0.8 and mode ~= "stand"
			look.go = math.clamp(look.go + (going and dt / 0.45 or -dt / 0.45), 0, 1)
			look.v += (math.clamp(Still.speed, Body.WALK, Body.RUN) - look.v) * (1 - math.exp(-dt * 10))
			look.ph += moved / (2 * Body.stride(look.v))
		end
		local f = math.floor(look.ph * 2)
		if f ~= foot then
			if f > foot and Still.speed > 1.2 then
				Howl.land(Still.speed)
				Eyes.kick(math.clamp(11 / math.max(4, Still.far), 0, 1.5) * math.clamp(Still.speed / 20, 0.3, 1))
			end
			foot = f
		end
		if mode == "run" and (Still.speed > Body.SCREAM or since > now_.since) then scream = 1 end
		-- who he looks at
		local at = mode == "stand" and ear or mode ~= "back" and target or nil
		if at then
			local q = cf:PointToObjectSpace(at)
			yaw = math.atan2(-q.X, -q.Z)
			pitch = math.atan2(q.Y - Body.HEIGHT + 0.4, math.sqrt(q.X * q.X + q.Z * q.Z))
			if math.abs(yaw) > 2.3 then yaw, pitch = 0, 0 end -- you are behind him: he can't turn it that far
			if mode == "run" then grab = ss((Body.NEAR[1] - math.sqrt(q.X * q.X + q.Z * q.Z)) / (Body.NEAR[1] - Body.NEAR[2])) end
		elseif mode == "seek" then
			yaw = 0.75 * math.sin(age * 1.9) + 0.25 * math.sin(age * 4.3)
		end
	end
	if scream > 0 and Still.scream <= 0 then since = t end
	Still.scream = scream
	if scream > 0 then
		local a = t - since
		jaw = 0.1 * ss(a / 0.12) + 0.9 * ss(a / 0.45) * (0.9 + 0.12 * math.noise(t * 9, 3.3) * 2)
	end
	local function ease(a: number, b: number, rate: number): number return a + (b - a) * (1 - math.exp(-dt * rate)) end
	look.jaw = scream > 0 and jaw or ease(look.jaw, 0, 7)
	look.grab = ease(look.grab, grab, 6)
	look.yaw, look.pitch = ease(look.yaw, yaw, mode == "stand" and 2.2 or 7), ease(look.pitch, pitch, 5)

	Still.x, Still.z = cf.X, cf.Z
	local _, turn = cf:ToOrientation()
	Still.yaw = turn
	local dx, dz = cf.X - ear.X, cf.Z - ear.Z
	Still.far = math.sqrt(dx * dx + dz * dz)
	Howl.step(dt, ear, cf.X, cf.Z, scream, held)
	root.CFrame = cf
	if Still.far > SEEN then return end
	if not plan then Body.pose(look, out) end
	tied += dt
	if tied < 0.35 and not plan then for k, i in TIE do out[i] = loose[k]:Lerp(out[i], ss(tied / 0.35)) end end
	-- always on from how he is right now: half round is as far one way as the other, and from a fixed beginning an arm would change its mind in the middle of it
	local w = ss(fading / (plan and 0.18 or slow))
	local on = faded < 1 and math.clamp((w - faded) / (1 - faded), 0, 1) or 1
	faded = w
	for i = 1, N do
		shown[i] = on < 1 and shown[i]:Lerp(out[i], on) or out[i]
		bones[i].Transform = shown[i]
	end
	Still.head = (cf * CFrame.new(0, Body.HEIGHT, -0.4)).Position
end

-- are you looking at him, close up?  Once a frame; says so once
function Still.stared(dt: number, cam: CFrame, zoom: number): boolean
	if now_.mode ~= "stand" or zoom < CLOSE or Still.far > 330 or not Office.inside(cam.X, cam.Z) then
		stared = 0
		return false
	end
	local to = Vector3.new(Still.x, math.clamp(cam.Y, 2, 7.6), Still.z) - cam.Position
	local off = math.acos(math.clamp(cam.LookVector:Dot(to.Unit), -1, 1))
	-- as big as he is, near by he takes up more of the picture
	if off > LOOK + math.atan2(1.4, to.Magnitude) or not Place.clear(cam.X, cam.Z, Still.x, Still.z) then
		stared = math.max(0, stared - dt * 2)
		return false
	end
	stared += dt
	if stared < HOLD then return false end
	stared = -1.5 -- and again, if nobody has listened
	return true
end

-- he has reached you: from here on your own screen runs the show
function Still.take(at: any, when_: number)
	mine, after = { at = at, since = when_ }, nil
	stared = 0
end
function Still.sure(info: any)
	now_ = info
	Still.mode, Still.since, Still.who = info.mode, info.since, info.who
	if mine then mine.at = info.at end
end
function Still.release()
	if not mine then return end
	mine = nil
	Still.hush()
	freeze()
end
-- no signal: not one sound more
function Still.hush()
	Howl.stop()
	lamp.Enabled = false
end
-- through your own eyes.  from: where your camera was
function Still.film(cam: Camera, at: any, from: CFrame, u: number, clock: number)
	local view = Body.eyes(at, u)
	local hit = math.exp(-u / 0.08) + 2.2 * math.exp(-math.max(0, u - Grip.SLAM) / 0.1) * (u > Grip.SLAM and 1 or 0)
	local wild = hit + 0.14 * ss((u - 0.5) / 0.6) * (u < Grip.SLAM and 1 or 0.5)
	local function shake(seed: number): number return math.noise(clock * 13, seed) * wild end
	view = view * CFrame.new(shake(3) * 0.16, shake(13) * 0.16, 0) * CFrame.Angles(shake(33) * 0.06, shake(43) * 0.06, shake(53) * 0.11)
	local w = ss(u / 0.22)
	cam.CFrame = w < 1 and from:Lerp(view, w) or view
	-- it goes out for a moment when you hit the floor
	local lit = 0.75 * ss((u - 0.1) / 0.3) * (1 - 0.85 * math.exp(-math.max(0, u - Grip.SLAM) / 0.16) * (u > Grip.SLAM and 1 or 0)) * (1 + 0.25 * math.noise(clock * 17, 5.5))
	lamp.Enabled, lamp.Brightness = lit > 0.02, lit;
	(lamp.Parent :: Attachment).WorldPosition = (view * CFrame.new(-0.9, 0.75, 0.2)).Position
	cam.FieldOfView = 70 - 9 * ss((u - 0.7) / 1.5) + 21 * ss((u - Grip.SWING + 0.08) / 0.2) - 16 * ss((u - Grip.SLAM) / 0.5)
end
Still.state = function() return { look = look, clip = clip, foot = foot, bones = bones, shown = shown, root = root, trail = trail, stared = stared } end
return Still
