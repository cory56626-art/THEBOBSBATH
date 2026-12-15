-- Server owns openings, the load rig and respawns. Clients own short-lived fragments.
local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local Debris = game:GetService("Debris")
local V = Vector3.new
local Destruction = {}

local function hide(p)
	p.CanCollide, p.Transparency = false, 1
	p.CanQuery = false
end

-- Use the original volume, even for planks that have already fallen away.
local function occupied(home, objects)
	local filter = OverlapParams.new()
	filter.FilterType = Enum.RaycastFilterType.Exclude
	filter.FilterDescendantsInstances = objects
	for p, state in home do
		for _, hit in workspace:GetPartBoundsInBox(state.cf,p.Size+V(0.2,0.2,0.2),filter) do
			if not hit.Anchored or hit.Name == "HumanoidRootPart" then return true end
		end
	end
	return false
end

local function release(part)
	part.Anchored = false
	part:SetNetworkOwner(nil)
end

local function wireSet(set, onBreak)
	local home, objects = {}, table.clone(set.parts)
	if set.weight then table.insert(objects,set.weight) end
	for _, p in objects do
		home[p] = { cf = p.CFrame, transparency = p.Transparency }
	end
	local broken, collapsed, repairAt = {}, false, 0
	local function queueRepair()
		local scheduled = repairAt > 0
		local delay = set.glass and 12 or 20
		repairAt = os.clock()+delay
		if scheduled then return end
		task.delay(delay,function()
			while os.clock() < repairAt or occupied(home,objects) do task.wait(1) end
			for p, state in home do
				p.Anchored = true
				p.AssemblyLinearVelocity, p.AssemblyAngularVelocity = Vector3.zero, Vector3.zero
				p.CFrame, p.Transparency = state.cf, state.transparency
				p.CanQuery, p.CanCollide = true, true
			end
			table.clear(broken)
			collapsed, repairAt = false, 0
			if set.prompt then set.prompt.Enabled = true end
		end)
	end
	local function collapse()
		if collapsed then return end
		collapsed = true
		set.prompt.Enabled = false
		for _, post in set.supports do hide(post) end
		for i, plank in set.deck do
			release(plank)
			plank.AssemblyAngularVelocity = V(0,0,(i-4)*1.4)
			plank.AssemblyLinearVelocity = V((i-4)*2,0,0)
		end
		onBreak("wood",set.deck[4])
		task.delay(4,function()
			for _, p in objects do
				p.Anchored = true
				hide(p)
			end
		end)
		queueRepair()
	end
	local function strike(p)
		if broken[p] or collapsed then return end
		broken[p] = true
		hide(p)
		onBreak(set.glass and "glass" or "wood",p)
		queueRepair()
		if set.glass then return end
		local count = 0
		for _, post in set.supports do if broken[post] then count += 1 end end
		if count >= 2 then collapse() end
	end

	-- Weather uses the same repair queue and occupied-space check as an ordinary impact.
	set.fracture=function()
		if set.glass then strike(set.parts[1]) else collapse() end
	end

	-- A narrow layer on either face sees incoming velocity before the physics solver stops the object.
	for _, p in (set.supports or set.parts) do
		local sensor = Instance.new("Part")
		sensor.Name, sensor.Anchored, sensor.CanCollide = "ImpactSensor", true, false
		sensor.CanQuery, sensor.Transparency = false, 1
		sensor.Size = p.Size + (set.glass and (p.Size.X < p.Size.Z and V(2.6,0,0) or V(0,0,2.6)) or V(2,0,2))
		sensor.CFrame, sensor.Parent = p.CFrame, p.Parent
		sensor.Touched:Connect(function(hit)
			if hit.Anchored or broken[p] or collapsed or home[hit] then return end
			local v = hit.AssemblyLinearVelocity
			local speed = if set.glass then math.abs(p.Size.X < p.Size.Z and v.X or v.Z) else v.Magnitude
			if speed >= (set.glass and 21 or 30) then strike(p) end
		end)
	end
	if set.glass then return end
	local weight = set.weight
	weight.Touched:Connect(function(hit)
		if not weight.Anchored and home[hit] then collapse() end
	end)
	set.prompt.Triggered:Connect(function(player)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not root or not set.prompt.Enabled or (root.Position-set.prompt.Parent.Position).Magnitude > 11 then return end
		set.prompt.Enabled = false
		release(weight)
		-- A prop may cushion the drop. Restore the rig even when the weight misses the deck.
		queueRepair()
	end)
end

function Destruction.wire(site, fx, dummies)
	if not PhysicsService:IsCollisionGroupRegistered("SiteFragments") then
		PhysicsService:RegisterCollisionGroup("SiteFragments")
	end
	for _, group in { "SiteFragments","Players","Dummies" } do
		PhysicsService:CollisionGroupSetCollidable("SiteFragments",group,false)
	end
	local function onBreak(kind,p)
		fx("fracture",{ kind = kind, cf = p.CFrame, size = p.Size, color = p.Color })
		dummies:notice(p.Position,kind)
	end
	for _, set in site.sets do wireSet(set,onBreak) end
	local nextRun = setmetatable({}, { __mode = "k" })
	site.run.Touched:Connect(function(hit)
		local c = hit.Parent
		if not c or not c:IsA("Model") or not Players:GetPlayerFromCharacter(c) then return end
		local root = c:FindFirstChild("HumanoidRootPart")
		if not root or root.AssemblyLinearVelocity.Z > -2 or (nextRun[c] or 0) > os.clock() then return end
		nextRun[c] = os.clock()+2
		local attach = Instance.new("Attachment")
		attach.Parent = root
		local drive = Instance.new("LinearVelocity")
		drive.Attachment0 = attach
		drive.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
		drive.LineDirection = V(0,0,-1)
		drive.LineVelocity = 53
		drive.MaxForce = 12000
		drive.Parent = attach
		Debris:AddItem(attach,0.68)
	end)
end

return Destruction
