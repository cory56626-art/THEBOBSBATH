-- cloud.py live tests/crawl.luau VERSION : on a real Roblox server somebody walks at a wall with a crawl hole in it, standing and on their knees
local Players, PS = game:GetService("Players"), game:GetService("PhysicsService")
for _, g in { "Hatch", "Low" } do if not PS:IsCollisionGroupRegistered(g) then PS:RegisterCollisionGroup(g) end end
PS:CollisionGroupSetCollidable("Hatch", "Low", false)
local hole = 3.9 -- Rooms.hole (the live kind of test can't load the game's own files)
local function block(x, y, z, sx, sy, sz, group)
	local p = Instance.new("Part") p.Anchored, p.Size, p.Position = true, Vector3.new(sx, sy, sz), Vector3.new(x, y, z)
	p.CollisionGroup = group or "Default" p.Parent = workspace
end
local X = 5000
block(X, -0.5, 0, 60, 1, 60)
block(X - 4.36, 4.575, 0, 3.3, 9.15, 0.6) block(X + 4.36, 4.575, 0, 3.3, 9.15, 0.6)
block(X, (9.15 + hole) / 2, 0, 6.58, 9.15 - hole, 0.6, "Hatch")
local out = {}
for _, low in { false, true } do
	local body = Players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R6)
	local human = body:FindFirstChildOfClass("Humanoid")
	human.WalkSpeed = low and 6.2 or 12
	body:PivotTo(CFrame.new(X, 3.1, 8)) body.Parent = workspace
	if low then for _, d in body:GetDescendants() do if d:IsA("BasePart") then d.CollisionGroup = "Low" end end end
	task.wait(1)
	local t, highest = 0, 0
	while t < 5 do human:Move(Vector3.new(0, 0, -1)) t += task.wait() highest = math.max(highest, body.HumanoidRootPart.Position.Y) end
	local p = body.HumanoidRootPart.Position
	table.insert(out, string.format("%s: from 8 studs in front of the wall to %.1f, %.1f to the side, middle of the body at %.2f, %.2f at most", low and "on your knees" or "standing", p.Z, p.X - X, p.Y, highest))
	body:Destroy()
end
return table.concat(out, " | ")
