--!strict
-- The wet footprints everybody leaves on the carpet after the pool rooms (Wet), until they have dried.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Wet = require(Shared:WaitForChild("Wet"))
local Prints = {}
local MOST = 80
-- the ball of the foot and the heel: how wide, and how far in front of the middle.  Flat round shapes, so there is no wrong way round for them
local MARKS = { { 0.8, 0.22 }, { 0.52, -0.44 } }
local FLAT = CFrame.Angles(0, 0, math.pi / 2)
local list: { { p: Wet.Print, marks: { Part } } } = {}

function Prints.add(p: Wet.Print)
	local at = CFrame.new(p.x, 0, p.z) * CFrame.Angles(0, p.yaw - p.side * 0.12, 0)
	local marks = {}
	for _, m in MARKS do
		local part = Instance.new("Part")
		part.Name = "Wet"
		part.Shape = Enum.PartType.Cylinder
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
		part.Material = Enum.Material.SmoothPlastic
		part.Color = Color3.fromRGB(34, 27, 12)
		part.Transparency = 1
		part.Size = Vector3.new(0.03, m[1], m[1])
		part.CFrame = at * CFrame.new(0, 0, -m[2]) * FLAT
		part.Parent = workspace
		table.insert(marks, part)
	end
	table.insert(list, { p = p, marks = marks })
	if #list > MOST then
		for _, part in (table.remove(list, 1) :: any).marks do part:Destroy() end
	end
end

local again = 0
function Prints.step(now: number)
	if now < again then return end
	again = now + 0.2
	for i = #list, 1, -1 do
		local l = list[i]
		local s = Wet.shows(l.p, now)
		for _, part in l.marks do
			if s > 0 then part.Transparency = 1 - 0.62 * math.sqrt(s) else part:Destroy() end
		end
		if s <= 0 then table.remove(list, i) end
	end
end
return Prints
