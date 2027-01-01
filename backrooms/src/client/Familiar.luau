--!strict
-- The Familiar on your screen (server Familiar, shared Tall).  While it pretends it is one more body in Others: the same steps, the same flashlight, the same way of walking,
-- so there is nothing to tell them apart by.  And the end, when it has you: that is filmed like everything else.
local Players = game:GetService("Players")
local Looks = game:GetService("ReplicatedStorage"):WaitForChild("Looks")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Gait = require(Shared:WaitForChild("Gait"))
local Place = require(Shared:WaitForChild("Place"))
local Power = require(Shared:WaitForChild("Power"))
local Tall = require(Shared:WaitForChild("Tall"))
local Others = require(script.Parent:WaitForChild("Others"))
local Feet = require(script.Parent:WaitForChild("Feet"))
local Torch = require(script.Parent:WaitForChild("Torch"))
local Stretch = require(script.Parent:WaitForChild("Stretch"))

local Familiar = { mode = "none", since = 0, who = 0, x = 0, z = 0, yaw = 0, far = math.huge, head = Vector3.zero, grown = 0 }
local LATE = 0.1 -- shown this long after it happens, like Remainder
local ss = Tall.ss
type Tint = { of: any, what: string, was: any, to: any }
type Body = { m: Model, p: Others.Person, sizes: { [string]: Vector3 }, tints: { Tint }, faded: number }
-- what goes out of it with the friendliness: the colours.  Skin goes grey, clothes and hair as good as black.  Its face stays as it is
local GREY, DARK = 0.72, 0.3
local function tints(m: Model): { Tint }
	local out = {}
	for _, d in m:GetDescendants() do
		if d:IsA("Clothing") then table.insert(out, { of = d, what = "Color3", was = d.Color3, to = Color3.new(DARK, DARK * 0.94, DARK * 0.9) })
		elseif d:IsA("SpecialMesh") and d.Parent and d.Parent.Name == "Handle" then table.insert(out, { of = d, what = "VertexColor", was = d.VertexColor, to = Vector3.one * DARK })
		elseif d:IsA("BasePart") and d.Parent == m and d.Name ~= "HumanoidRootPart" then
			local c = d.Color
			local g = (0.3 * c.R + 0.59 * c.G + 0.11 * c.B) * 0.66 + 0.04
			table.insert(out, { of = d, what = "Color", was = c, to = c:Lerp(Color3.new(g, g, g * 0.97), GREY) })
		end
	end
	return out
end
local function fade(b: Body, k: number)
	if math.abs(k - b.faded) < 0.02 and (k > 0 or b.faded == 0) and (k < 1 or b.faded == 1) then return end
	b.faded = k
	for _, t in b.tints do t.of[t.what] = k <= 0 and t.was or t.was:Lerp(t.to, k) end
end
local trail: { { number } } = {}
local waiting: { any } = {}
local now_: any = { mode = "none", since = 0, who = 0, count = -1, look = "" }
local body: Body? = nil
local tall = Tall.new()
local was: { at: number, x: number, z: number }? = nil
local vx, vz = 0, 0
local tipped, shrunk = 0, -99
local hid: Model? = nil -- whoever it has become: they aren't there any more

-- a body of its own, held up by nothing but us
local function take(from: Model): Body?
	from.Archivable = true
	local m = from:Clone()
	if not m then return nil end
	for _, d in m:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Animator") or d:IsA("Sound") or d.Name == "Shoe" then d:Destroy() end
	end
	local human = m:FindFirstChildOfClass("Humanoid")
	if human then
		human.EvaluateStateMachine = false
		human.PlatformStand = true
		human.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		human.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = d.Name == "HumanoidRootPart"
			d.CanCollide, d.CanTouch, d.CanQuery, d.CollisionGroup, d.LocalTransparencyModifier = false, false, false, "Ghost", 0
		elseif d:IsA("Decal") then
			d.LocalTransparencyModifier = 0
		end
	end
	local p = Others.read(m)
	if not p then
		m:Destroy()
		return nil
	end
	m.Name = "Body"
	m:SetAttribute("Light", false)
	m:SetAttribute("Low", false)
	local sizes = {}
	for _, n in { "Torso", "Left Arm", "Right Arm", "Left Leg", "Right Leg" } do
		local q = m:FindFirstChild(n)
		if q and q:IsA("BasePart") then sizes[n] = q.Size end
	end
	m.Parent = workspace
	return { m = m, p = p, sizes = sizes, tints = tints(m), faded = 0 }
end
local function drop()
	local b = body
	if not b then return end
	if b.p.shoes then Feet.drop(b.p.shoes) end
	Torch.drop(b.p)
	b.m:Destroy()
	body = nil
end
local function show(from: Instance?)
	local b = from and from:IsA("Model") and take(from) or nil
	if b then
		drop()
		body = b
	end
end

function Familiar.where(packet: buffer)
	local t = buffer.readf64(packet, 0)
	local last = trail[#trail]
	if last and t <= last[1] then return end
	local x, z = buffer.readf32(packet, 8), buffer.readf32(packet, 12)
	if last and (x - last[2]) ^ 2 + (z - last[3]) ^ 2 > 12 * 12 then table.clear(trail) end
	local flags = buffer.readu8(packet, 24)
	table.insert(trail, { t, x, z, buffer.readf32(packet, 16), buffer.readf32(packet, 20), flags % 2, flags // 2 % 2, flags // 4 / 3 })
	if #trail > 40 then table.remove(trail, 1) end
end
function Familiar.did(info: any)
	if info.count > now_.count then table.insert(waiting, info) end
end
-- it runs after you, or is about to
function Familiar.after(id: number): boolean return now_.who == id and (now_.mode == "turn" or now_.mode == "chase") end

local function wrap(a: number): number return (a + math.pi) % (2 * math.pi) - math.pi end
local function place(t: number): (number, number, number, number, boolean, boolean)
	local n = #trail
	if n == 0 then return now_.x or 0, now_.z or 0, now_.yaw or 0, 0, false, false end
	local i = n
	while i > 1 and trail[i][1] > t do i -= 1 end
	local p, q = trail[i], trail[math.min(i + 1, n)]
	local w = q[1] > p[1] and math.clamp((t - p[1]) / (q[1] - p[1]), 0, 1) or 0
	if i == n and n > 1 then
		p, q = trail[n - 1], trail[n]
		w = math.min((t - p[1]) / math.max(0.001, q[1] - p[1]), 1 + 0.12 / math.max(0.02, q[1] - p[1]))
	end
	return p[2] + (q[2] - p[2]) * w, p[3] + (q[3] - p[3]) * w, p[4] + wrap(q[4] - p[4]) * w, p[5] + (q[5] - p[5]) * w, q[6] == 1, q[7] == 1
end

local STEPS = { heavy = 2.1, deep = 0.64, far = 150 } -- its steps once it is tall: the same shoes, slower and a lot more weight
local function shaped(b: Body, l: Tall.Look)
	local pose, size = Tall.pose(tall, l)
	for n, s in size do
		local p = b.m:FindFirstChild(n) :: BasePart?
		local own = b.sizes[n]
		if p and own then
			local want = Vector3.new(own.X * s.X / (n == "Torso" and 2 or 1), own.Y * s.Y / 2, own.Z * s.Z)
			if (p.Size - want).Magnitude > 0.004 then p.Size = want end
		end
	end
	Others.put(b.p, pose, true)
	return pose
end
-- hands it its own arms and legs again
local function own(b: Body)
	for n, s in b.sizes do
		local p = b.m:FindFirstChild(n) :: BasePart?
		if p and p.Size ~= s then p.Size = s end
	end
end

-- once a frame, before the joints are put where they belong.  mine: it has you, and you have seen it do that since then
local function draw(dt: number, serverNow: number, ear: Vector3)
	local t = serverNow - LATE
	while waiting[1] and waiting[1].since <= t do
		now_ = table.remove(waiting, 1)
		if now_.mode == "turn" then Stretch.play(os.clock(), 1) elseif now_.mode == "leave" and Familiar.grown > 0.5 then Stretch.play(os.clock() + 0.35, 0.4) end
		if now_.mode == "none" then
			drop()
			table.clear(trail)
			hid = nil
		elseif now_.mode == "here" then
			hid, Familiar.grown = nil, 0
			tall = Tall.new()
			local from = Looks:FindFirstChild(now_.look) or Looks:WaitForChild(now_.look, 5)
			show(from)
		elseif now_.mode == "leave" then
			shrunk = now_.since
		end
	end
	Familiar.mode, Familiar.since, Familiar.who = now_.mode, now_.since, now_.who
	local b = body
	if not b then
		Familiar.far = math.huge
		return
	end
	local u = t - now_.since
	local x, z, yaw, pitch, low, light = place(t)
	if now_.mode == "catch" and now_.at then
		-- by the clock, the same on every screen
		local a = now_.at
		if u > Tall.SWAP and not hid then
			local p = Players:GetPlayerByUserId(now_.who)
			hid = p and p.Character or nil
			show(hid)
			b = body :: Body
		end
		local far = Tall.gone(u)
		x, z = a.x + math.sin(a.yaw) * far, a.z + math.cos(a.yaw) * far
		yaw = a.yaw + math.pi * ss((u - Tall.GO + 0.45) / 0.4)
		low, light = false, u > Tall.GO - 0.1 and Power.level(x, z) < 0.45
		pitch = -0.62 * ss((u - Tall.SWAP - 0.25) / 0.35) * (1 - ss((u - Tall.GO + 0.45) / 0.3))
	end
	if hid then
		for _, d in hid:GetDescendants() do
			if d:IsA("BasePart") or d:IsA("Decal") then d.LocalTransparencyModifier = 1 end
		end
	end
	b = b :: Body
	local w = was
	if w and serverNow > w.at then
		local k = 1 - math.exp(-dt * 16)
		local gone = (x - w.x) ^ 2 + (z - w.z) ^ 2 > 6 * 6
		vx += ((gone and 0 or (x - w.x) / (serverNow - w.at)) - vx) * k
		vz += ((gone and 0 or (z - w.z) / (serverNow - w.at)) - vz) * k
	end
	was = { at = serverNow, x = x, z = z }
	Familiar.x, Familiar.z, Familiar.yaw = x, z, yaw
	local at = Vector3.new(x, 3, z)
	local d = (at - ear).Magnitude
	Familiar.far = d
	Stretch.step(os.clock(), at, ear)
	b.p.root.CFrame = CFrame.new(at) * CFrame.Angles(0, yaw, 0)

	-- how much of it is showing
	local grown = 0
	if now_.mode == "turn" then grown = math.clamp(u / Tall.TURN, 0, 1)
	elseif now_.mode == "chase" then grown = 1
	elseif now_.mode == "catch" then grown = u < Tall.SWAP and 1 or 0
	elseif now_.mode == "leave" and Familiar.grown > 0 then grown = math.min(Familiar.grown, 1 - math.clamp((t - shrunk - 0.35) / Tall.BACK, 0, 1)) end
	Familiar.grown = grown
	fade(b, ss(grown * 1.15))
	if grown <= 0 then
		own(b)
		b.m:SetAttribute("Light", light)
		b.m:SetAttribute("Low", low)
		b.m:SetAttribute("Pitch", pitch)
		b.m:SetAttribute("Tired", trail[#trail] and trail[#trail][8] or 0)
		if d < 190 then Others.move(b.p, dt, ear, at, Vector3.new(vx, 0, vz)) else Torch.drop(b.p) end
		return
	end
	Torch.drop(b.p)
	local speed = math.sqrt(vx * vx + vz * vz)
	local foot = Tall.step(tall, dt, speed)
	-- its head: on you, and never quite straight
	local target = Players:GetPlayerByUserId(now_.who)
	local who = target and target.Character and target.Character:FindFirstChild("Head") :: BasePart?
	local eye = now_.who == (Players.LocalPlayer :: Player).UserId and ear or who and who.Position or ear
	local has = now_.mode == "catch" and math.clamp(1 - (u - Tall.DROP + 0.1) / 0.55, 0, 1) or 0
	local bow = has > 0 and ss(u / 0.24) * ss(has) or 0
	local close = now_.mode == "chase" and ss((15 - d) / 9) * 0.55 or 0
	local head = b.p.root.CFrame:PointToObjectSpace(eye)
	local hy = (b.m:FindFirstChild("Head") :: BasePart).Position.Y - 3
	local want = now_.mode == "catch" and 1.9 * Tall.hitch((u - 0.75) / 1.15, 4) * has or now_.mode == "chase" and 0.34 or 0.2 * grown
	tipped += (want - tipped) * (1 - math.exp(-dt * 14))
	local flat = math.sqrt(head.X ^ 2 + head.Z ^ 2)
	local pose = shaped(b, {
		grown = grown, bow = bow, reach = math.max(bow, close), tilt = tipped,
		yaw = math.clamp(math.atan2(-head.X, -head.Z), -1.2, 1.2), pitch = math.clamp(math.atan2(head.Y - hy, math.max(0.5, flat)), -1, 0.6), aim = head,
	})
	Familiar.head = (b.p.root.CFrame * pose.Head).Position
	if d < STEPS.far then
		if not b.p.shoes then b.p.shoes = Feet.new(b.p.root, STEPS.far) end
		local shoes = b.p.shoes :: Feet.Shoes
		shoes.deep = STEPS.deep
		if foot ~= 0 then Feet.down(shoes, foot, true, x, z, STEPS.heavy * (Place.clear(ear.X, ear.Z, x, z) and 1 or 0.3)) end
		Feet.step(shoes)
	end
end
function Familiar.step(dt: number, ear: Vector3) draw(dt, workspace:GetServerTimeNow(), ear) end

-- it has you: x, z, yaw is where it stands (Tall.spot).  Your own screen doesn't wait for the news
function Familiar.take(at: any, since: number)
	table.clear(waiting)
	now_ = { mode = "catch", since = since - LATE, who = (Players.LocalPlayer :: Player).UserId, count = now_.count, look = now_.look, at = at }
end
-- the server has seen it too: its clock counts from here on
function Familiar.sure(info: any) now_.count = math.max(now_.count, info.count) end
-- it never happened
function Familiar.release() hid = nil end

-- THE END, u seconds after it reached you.  Its face, as near as it goes; your camera on the floor; and then somebody gets up and walks away.  from: where your camera was
function Familiar.film(cam: Camera, at: any, from: CFrame, u: number, clock: number)
	local sx, sz = math.sin(at.yaw), math.cos(at.yaw)
	local eye = Vector3.new(at.px, 4.5, at.pz)
	if u < Tall.DROP then
		local head = Familiar.head
		local near = ss((u - 0.3) / 1.5)
		local p = eye:Lerp(Vector3.new(head.X, head.Y - 0.05, head.Z) - Vector3.new(sx, 0, sz) * 1.5, 0.35 + 0.6 * near)
		local wild = math.exp(-u / 0.11) + 0.05 + 0.1 * near
		local function shake(seed: number): number return math.noise(clock * 11, seed) * wild end
		local view = CFrame.lookAt(p + Vector3.new(shake(3), shake(13), shake(23)) * 0.4, head) * CFrame.Angles(shake(33) * 0.1, shake(43) * 0.1, shake(53) * 0.25)
		local w = ss(u / 0.17)
		cam.CFrame = w < 1 and from:Lerp(view, w) or view
		cam.FieldOfView = 66 - 12 * near
		return
	end
	local side = math.floor(at.px * 7 + at.pz * 3) % 2 == 0 and 1 or -1
	local rest = CFrame.new(at.px - sx * 0.8 + sz * 0.5 * side, 0.42, at.pz - sz * 0.8 - sx * 0.5 * side) * CFrame.Angles(0, at.yaw + math.pi, 0) * CFrame.Angles(math.rad(19), 0, 0) * CFrame.Angles(0, 0, side * math.rad(9))
	local k = (u - Tall.DROP) / 0.52
	if k < 1 then
		local go = 1 - (1 - k) ^ 1.6
		local hop = k < 0.66 and 0 or 0.4 * 4 * ((k - 0.66) / 0.34) * (1 - (k - 0.66) / 0.34)
		local left = (1 - k) ^ 1.4
		local fall = math.clamp(k / 0.66, 0, 1) ^ 2
		cam.CFrame = CFrame.new(eye.X + (rest.X - eye.X) * go, eye.Y + (rest.Y - eye.Y) * fall + hop, eye.Z + (rest.Z - eye.Z) * go) * rest.Rotation * CFrame.Angles(4.4 * left, 1.1 * left, -3.2 * left * side)
	else
		local s = u - Tall.DROP - 0.52
		cam.CFrame = rest * CFrame.Angles(0, 0, math.exp(-s * 5) * math.cos(s * 19) * 0.08)
	end
	cam.FieldOfView = 70
end
Familiar.LATE = LATE
Familiar.now = function(): any return now_ end
return Familiar
