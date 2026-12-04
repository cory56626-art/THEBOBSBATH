-- Build every prop the client makes (pantry items, dishes, helpers, party things, urns) and pose the helpers
-- through every action, so runtime errors in LarryProps show up here instead of on players' screens.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Data = require(ReplicatedStorage:WaitForChild("LarryData"))
local Props = require(ReplicatedStorage:WaitForChild("LarryProps"))
local fails = 0
local function check(what: string, f: () -> ())
	local ok, err = pcall(f)
	if not ok then
		fails += 1
		print("FAIL: " .. what .. ": " .. tostring(err))
	end
end
local n = 0
for name in Data.ITEMS do
	check("item " .. name, function()
		local m = Props.item(name)
		assert(m.PrimaryPart, "no PrimaryPart")
		m.Parent = workspace
		Props.place(m, CFrame.new(3, 4, 5) * CFrame.Angles(0, 1, 0))
		Props.place(m, CFrame.new(-3, 2, 1))
		n += 1
		m:Destroy()
	end)
end
for _, name in Data.STAFF_ORDER do
	check("staff " .. name, function()
		local rig = Props.staff(name)
		rig.model.Parent = workspace
		for _, action in { "idle", "walk", "pour", "pet", "clean", "grab", "hand", "water", "type", "knit", "shoo", "charge" } do
			local out = Props.poseStaff(rig, CFrame.new(0, 0, 0), { walk = if action == "walk" then 1 else 0, phase = 1.3, action = action,
				t = 2.5 })
			for p, cf in out do
				assert(typeof(cf) == "CFrame", "bad cframe for " .. p.Name)
			end
			local posed = 0
			for _ in out do
				posed += 1
			end
			local parts = 0
			for _, d in rig.model:GetDescendants() do
				if d:IsA("BasePart") then
					parts += 1
				end
			end
			assert(posed == parts, ("%s/%s: posed %d of %d parts"):format(name, action, posed, parts))
		end
		rig.model:Destroy()
	end)
end
check("balloon", function()
	local b = Props.balloon(Color3.new(1, 0, 0))
	assert(b.PrimaryPart)
	Props.place(b, CFrame.new(0, 0, 0))
end)
check("urn", function()
	local u = Props.urn()
	assert(u.PrimaryPart)
	Props.place(u, CFrame.new(0, 7, 0))
end)
check("party hat", function()
	assert(#Props.partyHat() == 5)
end)
print(("built %d items"):format(n))
print(if fails == 0 then "ALL PROP TESTS PASSED" else ("PROP FAILURES: %d"):format(fails))
