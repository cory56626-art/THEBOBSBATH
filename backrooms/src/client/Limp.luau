--!strict
-- Your body once he has it.  A copy of your avatar with every joint in our hands: hanging, hitting the floor, clawing at the carpet, dragged off by one leg.
-- It lives only on this screen, moved by the same clock as him, so his hand never lets go of the ankle.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Kill = require(Shared:WaitForChild("Kill"))

local Limp = {}
Limp.__index = Limp
-- part, the part it hangs on, the joint's name on both
local TREE = {
	{ "LowerTorso", "HumanoidRootPart", "Root" }, { "UpperTorso", "LowerTorso", "Waist" }, { "Head", "UpperTorso", "Neck" },
	{ "LeftUpperArm", "UpperTorso", "LeftShoulder" }, { "LeftLowerArm", "LeftUpperArm", "LeftElbow" }, { "LeftHand", "LeftLowerArm", "LeftWrist" },
	{ "RightUpperArm", "UpperTorso", "RightShoulder" }, { "RightLowerArm", "RightUpperArm", "RightElbow" }, { "RightHand", "RightLowerArm", "RightWrist" },
	{ "LeftUpperLeg", "LowerTorso", "LeftHip" }, { "LeftLowerLeg", "LeftUpperLeg", "LeftKnee" }, { "LeftFoot", "LeftLowerLeg", "LeftAnkle" },
	{ "RightUpperLeg", "LowerTorso", "RightHip" }, { "RightLowerLeg", "RightUpperLeg", "RightKnee" }, { "RightFoot", "RightLowerLeg", "RightAnkle" },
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
			local a, b = on:FindFirstChild(j[3] .. "RigAttachment") :: Attachment?, p:FindFirstChild(j[3] .. "RigAttachment") :: Attachment?
			if a and b then table.insert(self.joints, { part = p, on = on, a = CFrame.new(a.Position), b = CFrame.new(-b.Position), name = j[3], start = CFrame.new() }) end
		end
	end
	-- each arm and leg from its first joint on
	for _, j in self.joints do
		local side, what = j.name:match("^(%a-)(Shoulder)$")
		if not side then side, what = j.name:match("^(%a-)(Hip)$") end
		if side then
			local list = {}
			for _, n in what == "Hip" and { "UpperLeg", "LowerLeg", "Foot" } or { "UpperArm", "LowerArm", "Hand" } do
				local p = at[side .. n]
				if p then table.insert(list, p) end
			end
			table.insert(self.limbs, { on = j.on, a = j.a, parts = list, held = j.name == "RightHip" })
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
	self.from = self.root.CFrame
	-- how long the leg is that he holds you by
	local hip, foot = nil, nil
	for _, j in self.joints do
		if j.name == "RightHip" then hip = j elseif j.name == "RightAnkle" then foot = j end
	end
	self.leg, self.across = 2.75, 0.5
	if hip and foot then
		local c = self.root.CFrame
		for _, j in self.joints do
			if j.name == "Root" or j.name == "RightHip" or j.name == "RightKnee" then c = c * j.a * j.b end
		end
		local at = self.root.CFrame:ToObjectSpace(c * foot.a)
		self.leg, self.across = -at.Y, at.X
	end
	copy.Name = "Body"
	copy.Parent = workspace
	return self
end

local LIE = 0.62 -- how high the middle of a body lies

-- plan, u: which second of the kill.  hand: where his hand is.  held: where he holds you while you hang
function Limp:step(plan: Kill.Plan, u: number, dt: number, hand: CFrame, held: CFrame)
	-- the original keeps out of sight, whatever the game does to it
	for _, d in self.hid do d.LocalTransparencyModifier = 1 end
	local f = Vector3.new(-math.sin(plan.yaw), 0, -math.cos(plan.yaw))
	local up = Vector3.yAxis
	local pose: { [string]: CFrame } = {}
	local cf: CFrame
	local wave = function(speed: number, seed: number): number return math.noise(u * speed, seed) * 2 end
	if u < Kill.SLAM then
		-- off the floor, face to face with him, legs kicking at nothing
		local kick = ss((u - 0.25) / 0.3) * (1 - 0.75 * ss((u - 1.05) / 0.5))
		local hang = held * CFrame.new(0, -2.05, 0.15)
		if u < Kill.STILL then hang += Vector3.new(0, math.max(0, self.from.Y - hang.Y), 0) end -- never down through the floor
		local w = ss(u / 0.28)
		cf = self.from:Lerp(hang, w)
		for _, s in { 1, -1 } do
			local n = s == 1 and "Right" or "Left"
			pose[n .. "Hip"] = CFrame.Angles(rad(18 + 42 * math.sin(u * 15 + s * 1.5) * kick), 0, rad(6 * s))
			pose[n .. "Knee"] = CFrame.Angles(rad(-28 - 34 * (1 + math.sin(u * 15 + s * 1.5 + 1)) * kick), 0, 0)
			pose[n .. "Shoulder"] = CFrame.Angles(rad(112 + 14 * wave(5, s + 4) * kick), 0, rad(-14 * s))
			pose[n .. "Elbow"] = CFrame.Angles(rad(38 + 20 * wave(6, s + 9) * kick), 0, 0)
		end
		pose.Neck = CFrame.Angles(rad(12), 0, 0)
		for k, v in pose do pose[k] = CFrame.new():Lerp(v, w) end
		if u > Kill.STILL then
			-- and down, on your front, head toward where the camera goes
			local d = ss((u - Kill.STILL - 0.16) / (Kill.SLAM - Kill.STILL - 0.16)) ^ 1.6
			local flat = CFrame.fromMatrix(Vector3.new(plan.bx, LIE, plan.bz), f:Cross(up), f, up)
			cf = cf:Lerp(flat, d)
		end
	else
		local t = u - Kill.SLAM
		local taken = ss((u - Kill.TURN + 0.05) / 0.3) -- his hand closes on the ankle and lifts it
		local flat = CFrame.fromMatrix(Vector3.new(plan.bx, LIE + 0.55 * math.exp(-t * 9) * math.abs(math.sin(t * 15)), plan.bz), f:Cross(up), f, up)
		if taken <= 0 then
			cf = flat
			self.tail = nil
		elseif u > plan.gone then
			-- round the corner he lets go, and you stay where you are
			local p, w = self.root.CFrame, 1 - math.exp(-dt * 9)
			local way = Vector3.new(p.UpVector.X, 0, p.UpVector.Z).Unit
			cf = p:Lerp(CFrame.fromMatrix(Vector3.new(p.X, LIE, p.Z), way:Cross(up), way, up), w)
		else
			-- a rope with your weight on it: the foot goes where the hand goes, the rest of you comes after
			local ankle = hand.Position
			local chest = self.tail or Vector3.new(plan.bx, 0, plan.bz) + f * 0.9
			local gap = Vector3.new(chest.X - ankle.X, 0, chest.Z - ankle.Z)
			local reach = math.sqrt(math.max(1, (self.leg + 0.9) ^ 2 - (ankle.Y - LIE) ^ 2))
			local d = gap.Magnitude
			if d > reach then chest = Vector3.new(ankle.X, 0, ankle.Z) + gap / d * reach end
			chest = Vector3.new(chest.X, LIE + 0.16 * math.abs(wave(9, 3)) * ss((u - Kill.GO) / 0.3), chest.Z)
			self.tail = chest
			local along = (chest - ankle).Unit
			local side = along:Cross(up).Unit
			local drawn = CFrame.fromMatrix(ankle + along * self.leg, side, along, side:Cross(along)) * CFrame.Angles(0, rad(16 * wave(4, 7)) * ss((u - Kill.GO) / 0.4), 0) * CFrame.new(-self.across, 0, 0)
			cf = flat:Lerp(drawn, taken)
		end
		-- knocked out for a moment.  Then you lift your head, reach for the camera, and he pulls
		local wake = ss((t - 0.42) / 0.45)
		local claw = ss((u - Kill.TURN - 0.02) / 0.25) * (1 - ss((u - plan.gone) / 0.3))
		wake *= 1 - ss((u - plan.gone) / 0.4)
		local beat = u * 13
		pose.Neck = CFrame.Angles(rad(8 + 48 * wake + 8 * wave(5, 1) * claw), rad(30 * (1 - wake) + 16 * wave(3, 2) * claw), 0)
		pose.Waist = CFrame.Angles(rad(6 + 12 * wake), rad(10 * wave(3, 5) * claw), rad(8 * wave(4, 6) * claw))
		local reach = wake * (1 - claw)
		pose.RightShoulder = CFrame.Angles(rad(70 + 95 * reach + (88 + 24 * math.sin(beat)) * claw), 0, rad(-34 * (1 - reach) * (1 - claw) - 8))
		pose.RightElbow = CFrame.Angles(rad(70 * (1 - reach) * (1 - claw) + 12 + (22 - 22 * math.cos(beat)) * claw), 0, 0)
		pose.LeftShoulder = CFrame.Angles(rad(38 + 40 * wake * (1 - claw) + (122 - 24 * math.sin(beat)) * claw), 0, rad(50 * (1 - claw) + 8))
		pose.LeftElbow = CFrame.Angles(rad(48 * (1 - claw) + 12 + (22 + 22 * math.cos(beat)) * claw), 0, 0)
		pose.RightWrist = CFrame.Angles(rad(-20 * claw), 0, 0)
		pose.RightHip = CFrame.Angles(rad(10 * (1 - taken)), 0, rad(12 * (1 - taken)))
		pose.RightKnee = CFrame.Angles(rad(-24 * (1 - taken)), 0, 0)
		pose.LeftHip = CFrame.Angles(rad(-4 + (18 + 16 * wave(6, 8)) * claw), 0, rad(-14 - 14 * claw - 10 * wave(5, 11) * claw))
		pose.LeftKnee = CFrame.Angles(rad(-14 - (34 + 26 * wave(6, 12)) * claw), 0, 0)
	end
	self.root.CFrame = cf
	local settle = ss(u / 0.28)
	for _, j in self.joints do
		local want = pose[j.name] or CFrame.new()
		if settle < 1 then want = j.start:Lerp(want, settle) end
		j.part.CFrame = j.on.CFrame * j.a * want * j.b
	end
	-- arms and legs lie on the carpet, not in it
	do
		for _, limb in self.limbs do
			if limb.held and u > Kill.TURN - 0.1 then continue end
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
				local axis = arm:Cross(up)
				if axis.Magnitude < 0.05 then break end
				local turn = CFrame.new(pivot) * CFrame.fromAxisAngle(axis.Unit, math.min(0.6, -low / math.max(0.5, axis.Magnitude))) * CFrame.new(-pivot)
				for _, p in limb.parts do p.CFrame = turn * p.CFrame end
			end
		end
	end
	for _, e in self.extras do e.part.CFrame = e.on.CFrame * e.off end
end

function Limp:drop()
	self.copy:Destroy()
end

return Limp
