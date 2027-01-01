--!strict
-- A body that somebody has.  A copy of your avatar with every joint in our hands: hanging by the head and then without one (Kill), or with its face on the wrong side (Tall).
-- It lives only on this screen, moved by the same clock as whoever has it, so the hand never lets go of it.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Kill = require(Shared:WaitForChild("Kill"))
local Tall = require(Shared:WaitForChild("Tall"))
local Grip = require(Shared:WaitForChild("Grip"))
local Still = require(Shared:WaitForChild("Still"))

local Limp = {}
Limp.__index = Limp
-- part, the part it hangs on, what we call the joint, where that is on the one and on the other
local V = Vector3.new
local TREE: { { any } } = {
	{ "Torso", "HumanoidRootPart", "Root", V(0, 0, 0), V(0, 0, 0) }, { "Head", "Torso", "Neck", V(0, 1, 0), V(0, -0.5, 0) },
	{ "Left Arm", "Torso", "LeftShoulder", V(-1.5, 0.5, 0), V(0, 0.5, 0) }, { "Right Arm", "Torso", "RightShoulder", V(1.5, 0.5, 0), V(0, 0.5, 0) },
	{ "Left Leg", "Torso", "LeftHip", V(-0.5, -1, 0), V(0, 1, 0) }, { "Right Leg", "Torso", "RightHip", V(0.5, -1, 0), V(0, 1, 0) },
}
local rad = math.rad
local function ss(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- somebody's body once more, with nothing left in it that moves by itself (Body uses this too)
function Limp.copy(character: Model): Model?
	character.Archivable = true
	local copy = character:Clone()
	if not copy then return nil end
	for _, d in copy:GetDescendants() do
		if d:IsA("LuaSourceContainer") or d:IsA("Animator") or d:IsA("Sound") then d:Destroy() end
	end
	for _, d in copy:GetDescendants() do
		-- let go of, not taken out: clothes find their way round the body by them
		if d:IsA("JointInstance") or d:IsA("Constraint") or d:IsA("WeldConstraint") then (d :: any).Enabled = false end
		if d:IsA("Decal") then d.LocalTransparencyModifier = 0 end
	end
	local human = copy:FindFirstChildOfClass("Humanoid")
	if human then
		human.EvaluateStateMachine = false
		human.PlatformStand = true
		human.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		human.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanTouch, d.CanQuery = true, false, false, false
			-- a Humanoid makes the chest solid again behind our backs.  Your own copy then stood in your back when you looked all the way down, and
			-- shoved you along: 40 studs a second instead of 23
			d.CollisionGroup = "Ghost"
			d.LocalTransparencyModifier = 0
		end
	end
	return copy
end

-- character: whoever he has.  Theirs is hidden, this one takes its place
function Limp.new(character: Model): any
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then return nil end
	local copy = Limp.copy(character)
	if not copy then return nil end
	local self = setmetatable({ copy = copy, of = character, parts = {}, joints = {}, extras = {}, hid = {}, limbs = {} }, Limp) :: any
	local at = {} :: { [string]: BasePart }
	for _, d in copy:GetChildren() do
		if d:IsA("BasePart") then at[d.Name] = d end
	end
	self.root = at.HumanoidRootPart
	for _, j in TREE do
		local p, on = at[j[1]], at[j[2]]
		if p and on then
			local joint = { part = p, on = on, a = CFrame.new(j[4]), b = CFrame.new(-j[5]), name = j[3], start = CFrame.new() }
			table.insert(self.joints, joint)
			if j[3]:find("Hip") or j[3]:find("Shoulder") then table.insert(self.limbs, { on = on, a = joint.a, parts = { p } }) end
		end
	end
	local known = { [self.root] = true }
	for _, j in self.joints do
		known[j.part] = true
		-- the angle each joint has at this moment, so he starts from the pose you were in
		j.start = (j.on.CFrame * j.a):Inverse() * (j.part.CFrame * j.b:Inverse())
		j.start = j.start - j.start.Position
	end
	-- hats, hair, and anything on a body we don't know: carried along
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") and not known[d] then
			local on, best = self.root, math.huge
			for p in known do
				local gap = (p.Position - d.Position).Magnitude
				if gap < best and (p ~= self.root or #self.joints == 0) then best, on = gap, p end
			end
			table.insert(self.extras, { part = d, on = on, off = on.CFrame:Inverse() * d.CFrame })
		end
	end
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Decal") then
			table.insert(self.hid, d)
			d.LocalTransparencyModifier = 1
		end
	end
	-- while it happens to you, you don't see any of yourself
	self.all = {} :: { any }
	for _, d in copy:GetDescendants() do if d:IsA("BasePart") or d:IsA("Decal") then table.insert(self.all, d) end end
	self.seen = 0
	self.from = self.root.CFrame
	copy.Name = "Body"
	copy.Parent = workspace
	return self
end

-- cf: where the middle of it is.  head: where that is, once it is off.  w: how much of it is ours already, the rest is how it stood.  hide: it is the head you look out of
function Limp:put(cf: CFrame, pose: { [string]: CFrame }, w: number, settle: number, head: CFrame?, hide: boolean)
	-- the original keeps out of sight, whatever the game does to it
	for _, d in self.hid do d.LocalTransparencyModifier = 1 end
	self.root.CFrame = cf
	for _, j in self.joints do
		if head and j.name == "Neck" then
			j.part.CFrame = head
			continue
		end
		local want = CFrame.new():Lerp(pose[j.name] or CFrame.new(), w)
		if settle < 1 then want = j.start:Lerp(want, settle) end
		j.part.CFrame = j.on.CFrame * j.a * want * j.b
	end
	-- arms and legs lie on the carpet, not in it
	for _, limb in self.limbs do
		local pivot = (limb.on.CFrame * limb.a).Position
		for _ = 1, 2 do
			local low, at = 0, nil :: Vector3?
			for _, p in limb.parts do
				local c, h = p.CFrame, p.Size / 2
				local under = c.Y - (math.abs(c.RightVector.Y) * h.X + math.abs(c.UpVector.Y) * h.Y + math.abs(c.LookVector.Y) * h.Z) * 0.8
				if under < low then low, at = under, c.Position end
			end
			if not at then break end
			local arm = at - pivot
			local axis = arm:Cross(Vector3.yAxis)
			if axis.Magnitude < 0.05 then break end
			local turn = CFrame.new(pivot) * CFrame.fromAxisAngle(axis.Unit, math.min(0.6, -low / math.max(0.5, axis.Magnitude))) * CFrame.new(-pivot)
			for _, p in limb.parts do p.CFrame = turn * p.CFrame end
		end
	end
	for _, e in self.extras do e.part.CFrame = e.on.CFrame * e.off end
	local seen = hide and 1 or 0
	if self.seen ~= seen then
		self.seen = seen
		for _, d in self.all do d.LocalTransparencyModifier = seen end
	end
end

-- HE TAKES YOUR HEAD.  plan, u: which second of it (Kill).  mine: it is your own head, and you are in it
function Limp:torn(plan: Kill.Plan, u: number, mine: boolean?)
	local pose: { [string]: CFrame } = {}
	local wave = function(speed: number, seed: number): number return math.noise(u * speed, seed) * 2 end
	local hang, over = Kill.body(plan, u)
	local w = ss(u / 0.2)
	local off = u - Kill.RIP + 0.09
	-- your legs kick at nothing, your hands are at his arm.  At every pull all of it goes stiff.  And then there is nobody in it
	local stiff = math.exp(-((u - Kill.PULL - 0.09) / 0.1) ^ 2) + math.exp(-((u - Kill.AGAIN - 0.09) / 0.1) ^ 2) + math.exp(-((u - Kill.RIP) / 0.09) ^ 2)
	local kick = ss((u - 0.2) / 0.25) * (1 - ss(off / 0.1)) * (1 - 0.8 * math.min(1, stiff))
	local alive = 1 - ss(off / 0.16)
	local limp = 1 - alive
	local swing = off > 0 and math.exp(-off * 2.4) * math.sin(off * 9) or 0
	local flung = math.sin(math.clamp(over * 1.15, 0, 1) * math.pi) -- falling, the arms come after
	local lies = ss((over - 0.55) / 0.45)
	for _, s in { 1, -1 } do
		local n = s == 1 and "Right" or "Left"
		-- your arms and legs are one piece each: they point to where the hand or the foot would be if they bent
		local knee = CFrame.Angles(rad((-28 - 34 * (1 + math.sin(u * 16 + s * 1.5 + 1))) * kick - 30 * flung * limp), 0, 0)
		local elbow = CFrame.Angles(rad((26 + 20 * wave(6, s + 9)) * alive), 0, 0)
		pose[n .. "Hip"] = CFrame.Angles(rad((14 + 44 * math.sin(u * 16 + s * 1.5)) * kick + 10 * swing * limp - 8 * stiff * alive + 34 * limp * (1 - lies) * flung), 0, rad(6 * s * alive + (s == 1 and 7 or 15) * s * lies)) * CFrame.new():Lerp(knee, 0.5)
		pose[n .. "Shoulder"] = CFrame.Angles(rad((128 + 16 * wave(5, s + 4)) * alive * ss((u - 0.1) / 0.3) + (16 * swing + 118 * flung) * limp), 0, rad(-16 * s * alive + (s == 1 and 62 or 38) * s * lies)) * CFrame.new():Lerp(elbow, 0.5)
	end
	pose.Neck = CFrame.Angles(rad(10), 0, 0)
	self:put(self.from:Lerp(hang, w), pose, w, ss(u / 0.28), off > 0 and Limp.head(plan, u) or nil, mine == true and u < Kill.OFF)
end

-- your head, once it is off: in his hand, and after that on the floor
local OPENS = Kill.OFF + 0.3
function Limp.head(plan: Kill.Plan, u: number): CFrame
	local held = Kill.lens(plan, math.min(u, OPENS)) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(rad(8), 0, rad(9 * math.exp(-math.max(0, u - Kill.RIP) * 2) * math.sin(u * 11)))
	local t = u - OPENS
	if t <= 0 then return held end
	-- past the rest of you, and it rolls out
	local high = held.Y - 0.6
	local lands = math.sqrt(2 * high / 52)
	local dx, dz = plan.rx - held.X, plan.rz - held.Z
	local far = math.max(0.1, math.sqrt(dx * dx + dz * dz))
	local gone = t < lands and 0.62 * t / lands or 1 - 0.38 * math.exp(-(t - lands) * 3.2)
	local s = t - lands
	local y = s < 0 and high - 26 * t * t or s < 0.26 and 26 * s * (0.26 - s) * 1.6 or 0
	return CFrame.new(held.X + dx * gone, 0.6 + y, held.Z + dz * gone) * CFrame.fromAxisAngle(Vector3.new(dz / far, 0, -dx / far), gone * far * 1.6) * held.Rotation
end

-- IT TURNS YOUR HEAD ROUND.  at: where you stood and where it stands (Tall.spot).  Onto your knees, and then onto your chest.  Your face looks at the ceiling
function Limp:snapped(at: any, u: number, mine: boolean?)
	local pose: { [string]: CFrame } = {}
	local cf, sink, over = Tall.body(at, u)
	local w = ss(u / 0.07)
	local turned = ss((u - Tall.SNAP) / 0.06)
	local t = math.max(0, u - Tall.LET)
	local lies = ss((over - 0.6) / 0.4)
	pose.Neck = CFrame.Angles(0, rad(172) * turned, 0) * CFrame.Angles(rad(-12 * turned), 0, rad(24 * turned + 9 * math.exp(-t * 3) * math.sin(t * 15)))
	local jerk = math.exp(-((u - Tall.SNAP - 0.03) / 0.05) ^ 2)
	for _, s in { 1, -1 } do
		local n = s == 1 and "Right" or "Left"
		pose[n .. "Hip"] = CFrame.Angles(rad(-90 * sink + 90 * over + 14 * jerk), 0, rad((s == 1 and 5 or 11) * s * (sink + lies) / 2))
		pose[n .. "Shoulder"] = CFrame.Angles(rad(38 * jerk + 55 * math.sin(math.clamp(over * 1.1, 0, 1) * math.pi) + (s == 1 and 150 or 12) * lies), 0, rad(s * (30 * jerk + (s == 1 and 24 or 16) * lies)))
	end
	self:put(self.from:Lerp(cf, w), pose, w, ss(u / 0.08), nil, mine == true and u < Tall.OFF)
end

-- HE PUTS IT INTO THE FLOOR.  at: where he stands for it (Grip), so your head is wherever his hand is (Still.eyes)
function Limp:slammed(at: any, u: number, mine: boolean?)
	local pose: { [string]: CFrame } = {}
	local wave = function(speed: number, seed: number): number return math.noise(u * speed, seed) * 2 end
	local head = Still.eyes(at, math.min(u, Grip.OFF)).Position
	local _, face = Still.root(at, u):ToOrientation()
	local him = Vector3.new(math.sin(face), 0, math.cos(face)) -- from you to him
	-- it hangs on his hand; then it is swung over, and comes down flat on its back, its feet to him
	local over = ss((u - Grip.SWING - 0.08) / (Grip.SLAM - Grip.SWING - 0.06))
	local after = u - Grip.SLAM
	local up = (Vector3.yAxis * math.cos(over * math.pi / 2) - him * math.sin(over * math.pi / 2)).Unit
	local front = (him * math.cos(over * math.pi / 2) + Vector3.yAxis * math.sin(over * math.pi / 2)).Unit
	local at_ = head - up * 2.05
	if over < 0.02 and at_.Y < 3 then at_ += Vector3.new(0, 3 - at_.Y, 0) end
	if after > -0.05 then at_ = Vector3.new(at_.X, math.max(0.5, 0.5 + 0.7 * math.exp(-math.max(0, after) * 9) * math.abs(math.sin(math.max(0, after) * 14))), at_.Z) end
	local cf = CFrame.fromMatrix(at_, front:Cross(up), up)
	local alive = 1 - ss((after + 0.04) / 0.08)
	local kick = ss((u - 0.25) / 0.25) * alive
	local flung = math.sin(math.clamp(over, 0, 1) * math.pi)
	local jolt = after > 0 and math.exp(-after * 7) or 0
	for _, s in { 1, -1 } do
		local n = s == 1 and "Right" or "Left"
		-- it kicks at nothing and pulls at his arm.  Then there is nobody in it
		pose[n .. "Hip"] = CFrame.Angles(rad((12 + 42 * math.sin(u * 17 + s * 1.5)) * kick - 50 * flung + 34 * jolt), 0, rad(6 * s * alive + (s == 1 and 14 or 7) * s * (1 - alive)))
		pose[n .. "Shoulder"] = CFrame.Angles(rad((136 + 14 * wave(6, s + 4)) * alive * ss((u - 0.1) / 0.3) + 60 * flung + 30 * jolt), 0, rad(-14 * s * alive + (s == 1 and 74 or 38) * s * (1 - alive)))
	end
	pose.Neck = CFrame.Angles(rad(8 - 16 * (1 - alive)), rad(26 * (1 - alive)), 0)
	local w = ss(u / 0.2)
	self:put(self.from:Lerp(cf, w), pose, w, ss(u / 0.2), nil, mine == true and u < Grip.OFF)
end

function Limp:drop()
	self.copy:Destroy()
end
-- it never happened: they get their own body back
function Limp:undo()
	for _, d in self.hid do d.LocalTransparencyModifier = 0 end
	self.copy:Destroy()
end

return Limp
