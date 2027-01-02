--!strict
-- Everybody else's body, and the shadow of your own: an R6 body in here has no animation from Roblox, it gets every pose from Gait.  Each screen works it out by
-- itself from how fast somebody goes and which way they look, so nothing but that has to be sent.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Gait = require(Shared:WaitForChild("Gait"))
local Place = require(Shared:WaitForChild("Place"))
local Feet = require(script.Parent:WaitForChild("Feet"))
local Torch = require(script.Parent:WaitForChild("Torch"))

local Others = { seen = 0 }
local FAR, HEARD = 190, 75 -- studs: nobody is moved beyond the one, and their steps are heard up to the other
local BOTH = { "Left Arm", "Right Arm", "Left Leg", "Right Leg", "Head" }
type Joint = { j: Motor6D, a: CFrame, b: CFrame, on: string }
export type Person = { of: Model, root: BasePart, torso: BasePart, joints: { Joint }, hip: Joint?, g: Gait.State, shoes: Feet.Shoes?, lamp: any, lit: boolean? }
local people: { [Player]: Person } = {}

-- the joints of somebody's body, ready to be turned
function Others.read(c: Model): Person?
	local root, torso = c:FindFirstChild("HumanoidRootPart") :: BasePart?, c:FindFirstChild("Torso") :: BasePart?
	if not root or not torso then return nil end
	local p: Person = { of = c, root = root, torso = torso, joints = {}, hip = nil, g = Gait.new(), shoes = nil, lamp = nil }
	for _, d in c:GetDescendants() do
		if d:IsA("Motor6D") and d.Part0 and d.Part1 then
			local it = { j = d, a = d.C0:Inverse(), b = d.C1, on = d.Part1.Name }
			if d.Part0 == root and d.Part1 == torso then p.hip = it elseif d.Part0 == torso and table.find(BOTH, it.on) then table.insert(p.joints, it) end
		end
	end
	return p
end
-- whole: the chest too.  Not your own: it is solid, and a chest that leans would shove you along
function Others.put(p: Person, pose: Gait.Pose, whole: boolean)
	local chest = pose.Torso
	if whole and p.hip then p.hip.j.Transform = p.hip.a * chest * p.hip.b end
	local back = chest:Inverse()
	for _, it in p.joints do
		if whole or it.on ~= "Head" then it.j.Transform = it.a * back * pose[it.on] * it.b end
	end
end

local function number_(c: Model, name: string): number
	local v = c:GetAttribute(name)
	return type(v) == "number" and v or 0
end
function Others.step(dt: number, ear: Vector3)
	Others.seen = 0
	for _, player in Players:GetPlayers() do
		if player == Players.LocalPlayer then continue end
		local c = player.Character
		local p = people[player]
		if p and (p.of ~= c or not p.root.Parent) then
			if p.shoes then Feet.drop(p.shoes) end
			Torch.drop(p)
			p, people[player] = nil, nil
		end
		if not p then
			if not c or not c.Parent then continue end
			p = Others.read(c)
			if not p then continue end
			people[player] = p
		end
		local q = p :: Person
		local at = q.root.Position
		local d = (at - ear).Magnitude
		if d > FAR or q.root.Anchored and not (c and c:GetAttribute("Seat")) then
			Torch.drop(q)
			continue
		end
		Others.seen += 1
		Others.move(q, dt, ear, at, q.root.AssemblyLinearVelocity)
	end
end
-- one of them, this frame.  v: how fast they go.  The rest of it is written on their body (server, Aim)
function Others.move(q: Person, dt: number, ear: Vector3, at: Vector3, v: Vector3)
	local look, right = q.root.CFrame.LookVector, q.root.CFrame.RightVector
	local c, d = q.of, (at - ear).Magnitude
	local g = q.g
	local on = c and c:GetAttribute("Light") == true
	g.light += ((on and 1 or 0) - g.light) * (1 - math.exp(-dt * 10))
	g.pitch += (number_(q.of, "Pitch") - g.pitch) * (1 - math.exp(-dt * 12))
	g.tired += (number_(q.of, "Tired") - g.tired) * (1 - math.exp(-dt * 2))
	g.low += ((c and c:GetAttribute("Low") == true and 1 or 0) - g.low) * (1 - math.exp(-dt * 9))
	g.sit += ((c and c:GetAttribute("Seat") and 1 or 0) - g.sit) * (1 - math.exp(-dt * 7))
	g.lean += (number_(q.of, "Lean") - g.lean) * (1 - math.exp(-dt * 9))
	local foot = Gait.step(g, dt, v.X * look.X + v.Z * look.Z, v.X * right.X + v.Z * right.Z, math.atan2(-look.X, -look.Z))
	local pose = Gait.pose(g)
	Others.put(q, pose, true)
	if d < HEARD then
		if not q.shoes then q.shoes = Feet.new(q.root, HEARD) end
		local shoes = q.shoes :: Feet.Shoes
		if foot ~= 0 then Feet.down(shoes, foot, g.run > 0.5, at.X, at.Z, (Place.clear(ear.X, ear.Z, at.X, at.Z) and 1 or 0.3) * (1 - 0.6 * g.low)) end
		Feet.step(shoes)
	end
	if on ~= q.lit then
		if q.lit ~= nil and d < 32 then Torch.heard(q.root, on) end
		q.lit = on
	end
	Torch.other(q, on, q.root.CFrame * pose["Right Arm"], d)
end
Players.PlayerRemoving:Connect(function(player)
	local p = people[player]
	if p then
		if p.shoes then Feet.drop(p.shoes) end
		Torch.drop(p)
	end
	people[player] = nil
end)
function Others.start(where: () -> Vector3)
	RunService.PreSimulation:Connect(function(dt: number) Others.step(dt, where()) end)
end
return Others
