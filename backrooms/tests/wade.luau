-- cloud.py live tests/wade.luau VERSION : in a real private server, where things fall and float: does a real avatar wade through water like the pool rooms',
-- or does it swim, float or get stuck?  (Nothing here may use the game's own files, so it builds a pool with the same steps and water off to one side.)
local out = {}
local function say(...) table.insert(out, string.format(...)) end
local X, Z = -400, 0
local function block(x0: number, x1: number, y: number)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = Vector3.new(x1 - x0, y + 8, 24)
	p.Position = Vector3.new(X + (x0 + x1) / 2, (y - 8) / 2, Z)
	p.Parent = workspace
end
local plan = { { -20, 0, 0 }, { 0, 1.5, -0.9 }, { 1.5, 3, -1.8 }, { 3, 40, -2.7 }, { 40, 41.5, -1.8 }, { 41.5, 43, -0.9 }, { 43, 60, 0 }, { 60, 61.5, -0.75 }, { 61.5, 90, -1.5 }, { 90, 91.5, -0.75 }, { 91.5, 120, 0 } }
for _, b in plan do block(b[1], b[2], b[3]) end
local function floor(x: number): number for _, b in plan do if x >= b[1] and x < b[2] then return b[3] end end return 0 end
local size = Vector3.new(160, 4, 24)
local kind, full = {}, {}
for x = 1, 40 do kind[x], full[x] = { table.create(6, Enum.Material.Water) }, { table.create(6, 0.85) } end
workspace.Terrain:WriteVoxels(Region3.new(Vector3.new(X - 20, -4, Z - 12), Vector3.new(X - 20, -4, Z - 12) + size), 4, kind, full)
for _, how in { "wades", "with swimming left on" } do
	local body = game:GetService("Players"):CreateHumanoidModelFromDescriptionAsync(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	local human = body:FindFirstChildOfClass("Humanoid") :: Humanoid
	human.JumpHeight = 0
	if how == "wades" then human:SetStateEnabled(Enum.HumanoidStateType.Swimming, false) end
	body:PivotTo(CFrame.new(X - 12, 3.4, Z))
	body.Parent = workspace
	local root = body:FindFirstChild("HumanoidRootPart") :: BasePart
	task.wait(1)
	local states, t, line, high, low, tall = {}, 0, {}, 0, 0, root.Position.Y
	while t < 20 and root.Position.X < X + 104 do
		local f = floor(root.Position.X - X)
		human.WalkSpeed = 12 * (f < -2 and 0.72 or f < -1 and 0.9 or 1)
		human:MoveTo(Vector3.new(X + 110, 0, Z))
		t += task.wait()
		local p = root.Position
		states[human:GetState().Name] = (states[human:GetState().Name] or 0) + 1
		if #line < t / 0.9 then table.insert(line, string.format("%.0f:%.2f", p.X - X, p.Y - f)) end
		high, low = math.max(high, p.Y - f - tall), math.min(low, p.Y - f - tall)
	end
	local s = "" for k, v in states do s ..= " " .. k .. " " .. v end
	say("%s: %.0f studs in %.1f s, %.2f tall on dry floor, up to %.2f more and %.2f less on the way (steps are 0.9).  studs along:height over the floor %s.  states%s", how, root.Position.X - X + 12, t, tall, high, low, table.concat(line, " "), s)
	body:Destroy()
end
return table.concat(out, " | ")
