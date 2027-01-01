-- cloud.py live tests/doorway.luau VERSION : on a real Roblox server: are the shapes of the doors there, and does somebody get through an open one and not through a shut one?
local Players, RS = game:GetService("Players"), game:GetService("ReplicatedStorage")
local out, X = {}, 6000
local function block(x, y, z, sx, sy, sz)
	local p = Instance.new("Part") p.Anchored, p.Size, p.Position = true, Vector3.new(sx, sy, sz), Vector3.new(x, y, z) p.Parent = workspace
	return p
end
for _, p in RS.Bodies.Doors:GetChildren() do
	local skin = p:FindFirstChildOfClass("SurfaceAppearance")
	table.insert(out, string.format("%s %.2f %.2f %.2f%s", p.Name, p.MeshSize.X, p.MeshSize.Y, p.MeshSize.Z, skin and " wood" or ""))
	if skin then local c = skin:Clone() c.Color = Color3.fromRGB(74, 104, 84) assert(c.Color ~= skin.Color, "no paint") end
end
block(X, -0.5, 0, 60, 1, 60)
block(X - 5.92, 4.575, 0, 8, 9.15, 0.6) block(X + 5.92, 4.575, 0, 8, 9.15, 0.6) block(X, 8.815, 0, 3.84, 0.67, 0.6)
local door = block(X, 4.21, 0, 3.72, 8.42, 0.5)
for _, shut in { true, false } do
	door.CanCollide = shut
	local body = Players:CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R6)
	local human = body:FindFirstChildOfClass("Humanoid")
	human.WalkSpeed = 23
	body:PivotTo(CFrame.new(X + 0.6, 4.6, 12)) body.Parent = workspace
	task.wait(1)
	local t = 0
	while t < 2 do human:Move(Vector3.new(0, 0, -1)) t += task.wait() end
	table.insert(out, string.format("%s: running at it from 12 studs, now at %.1f", shut and "shut" or "open", body.HumanoidRootPart.Position.Z))
	body:Destroy()
end
return table.concat(out, " | ")
