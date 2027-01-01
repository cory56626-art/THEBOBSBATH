# does the body you see when you look down ever push you along?  python tests/shove.py VERSION
# The game's own Body and Limp (from src/client) on a real Roblox server, on copies of the owner's avatar that really run: every way of looking, forwards, backwards, sideways, standing still
import os, sys
here = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, os.path.join(here, 'tools')); import cloud
code = lambda n, at='client': open(os.path.join(here, 'src', at, n + '.luau')).read()
SCRIPT = '''
local floor = Instance.new("Part") floor.Anchored = true floor.Size = Vector3.new(1200, 4, 400) floor.Position = Vector3.new(-900, -2, 0) floor.Parent = workspace
task.wait(1)
local given = { Place = { reach = function() return 3 end }, Kill = setmetatable({}, { __index = function() return 1 end }), Tall = setmetatable({}, { __index = function() return 1 end }) } -- open floor on all sides
local function require(m) return given[m.Name] end
local script = { Parent = { WaitForChild = function(_, name) return { Name = name } end } }
given.Limp = (function() LIMP
end)()
given.Gait = (function() GAIT
end)()
local function body() BODY
end
local Players = game:GetService("Players")
local proto = Players:CreateHumanoidModelFromDescriptionAsync(Players:GetHumanoidDescriptionFromUserIdAsync(game.CreatorId), Enum.HumanoidRigType.R6)
local id = proto.Animate.run:FindFirstChildOfClass("Animation").AnimationId
local list = {}
for i, w in { { 0, 1, 0, "forwards" }, { 40, 1, 0, "forwards" }, { 60, 1, 0, "forwards" }, { 70, 1, 0, "forwards" }, { 80, 1, 0, "forwards" }, { 80, -1, 0, "backwards" }, { 80, 0, 1, "sideways" }, { 80, 1, 1, "at a slant" }, { -1, 1, 0, "forwards" } } do
	local c = proto:Clone()
	local human, root = c:FindFirstChildOfClass("Humanoid"), c.HumanoidRootPart
	human.JumpHeight, human.AutoRotate = 0, false
	c:PivotTo(CFrame.new(-1200, 3.4, i * 32 - 180) * CFrame.Angles(0, -math.pi / 2, 0)) c.Parent = workspace
	root:SetNetworkOwner(nil)
	local a = Instance.new("Animation") a.AnimationId = id human:FindFirstChildOfClass("Animator"):LoadAnimation(a):Play()
	table.insert(list, { w = w, c = c, human = human, root = root, Body = w[1] >= 0 and body() or nil, g = given.Gait.new(), trail = {}, most = 0, still = 0 })
end
local t = 0
while t < 9 do
	local dt = task.wait() t += dt
	for _, b in list do
		local p, w = b.root.Position, b.w
		b.human.WalkSpeed = 23
		b.human:Move(t < 6 and Vector3.new(w[2], 0, w[3]) or Vector3.zero)
		b.root.CFrame = CFrame.new(p) * CFrame.Angles(0, -math.pi / 2, 0)
		-- Roblox holds the camera half a stud behind your eyes, along the way you look
		given.Gait.step(b.g, dt, w[2] * 23, w[3] * 23, -math.pi / 2)
		if b.Body then b.Body.step(os.clock(), dt, { CFrame = CFrame.new(p.X, 4.55, p.Z) * CFrame.Angles(0, -math.pi / 2, 0) * CFrame.Angles(-math.rad(w[1]), 0, 0) * CFrame.new(0, 0, 0.5) }, b.c, b.g, nil, 0, 0) end
		table.insert(b.trail, { t, p })
		while t - b.trail[1][1] > 0.3 do table.remove(b.trail, 1) end
		local v = ((p - b.trail[1][2]) * Vector3.new(1, 0, 1)).Magnitude / math.max(0.15, t - b.trail[1][1])
		if t > 1.5 and t < 6 then b.most = math.max(b.most, v) elseif t > 7.5 then b.still = math.max(b.still, v) end
	end
end
local out, bad = {}, 0
for _, b in list do
	local w, solid = b.w, 0
	if b.Body then for _, q in b.Body.you and b.Body.you.parts or {} do if q.CanCollide then solid += 1 end end end
	local ok = b.most < 25 and b.most > 20 and b.still < 0.3 and (not b.Body or b.Body.you ~= nil)
	if not ok then bad += 1 end
	table.insert(out, string.format("%s %s, running %s: %.1f at most; standing still %.1f; %d solid pieces", ok and "ok    " or "WRONG ", w[1] < 0 and "no body to see" or "looking " .. w[1] .. " down", w[4], b.most, b.still, solid))
end
table.insert(out, bad == 0 and "all right" or bad .. " WRONG")
return table.concat(out, " | ")
'''.replace('LIMP', code('Limp')).replace('BODY', code('Body')).replace('GAIT', code('Gait', 'shared'))
if __name__ == '__main__':
    r = cloud.live(SCRIPT, sys.argv[1]); print(str(r).replace(' | ', '\n'))
