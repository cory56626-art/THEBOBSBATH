-- Runs inside Roblox (tools/bake_characters.py). Loads the uploaded characters, strips what Roblox's importer adds that the
-- game doesn't use, puts classic Motor6D joints where the skeleton's joints are, and returns them as one .rbxm in base64.
local IDS = {--[[IDS]]}
local Characters = (function() --[[LIST]] end)()
local InsertService, AssetService, Serialization, Encoding = game:GetService("InsertService"), game:GetService("AssetService"), game:GetService("SerializationService"), game:GetService("EncodingService")
local FACE = { Jaw = true, EyeR = true, EyeL = true, LidR = true, LidL = true, LowR = true, LowL = true, BrowR = true, BrowL = true }
local out, notes = {}, {}
for key, id in IDS do
	local got
	for try = 1, 6 do
		local ok, r = pcall(function() return InsertService:LoadAsset(id) end)
		if ok then got = r break end
		task.wait(try)
	end
	assert(got, "could not load " .. key)
	local src = got:GetChildren()[1]
	local m = Instance.new("Model")
	m.Name = key
	local info = Characters.LIST[key]
	-- joints first: they read the importer's attachments
	for _, d in src:GetDescendants() do
		if d:IsA("AnimationConstraint") then
			local a0, a1 = d.Attachment0, d.Attachment1
			local j = Instance.new("Motor6D")
			j.Name, j.Part0, j.Part1, j.C0, j.C1 = d.Name, a0.Parent, a1.Parent, a0.CFrame, a1.CFrame
			j.Parent = a1.Parent
		end
	end
	for _, d in src:GetDescendants() do
		if d:IsA("AnimationConstraint") or d:IsA("BallSocketConstraint") or d:IsA("NoCollisionConstraint") or d:IsA("ValueBase") or d:IsA("Attachment") and not d:IsA("Bone") then
			d:Destroy()
		end
	end
	-- one convex hull per body part: cheap and steady for a ragdoll (a running game can't set CollisionFidelity, but it can
	-- make a mesh part with one and copy it over)
	local waiting = 0
	for _, p in src:GetChildren() do
		if p:IsA("MeshPart") then
			waiting += 1
			task.spawn(function()
				for try = 1, 5 do
					local ok, r = pcall(function()
						p:ApplyMesh(AssetService:CreateMeshPartAsync(p.MeshContent, { CollisionFidelity = Enum.CollisionFidelity.Hull, RenderFidelity = Enum.RenderFidelity.Automatic }))
					end)
					if ok then break end
					if try == 5 then warn(key, p.Name, r) end
					task.wait(try)
				end
				waiting -= 1
			end)
		end
	end
	while waiting > 0 do task.wait() end
	local parts, bones = 0, 0
	for _, p in src:GetChildren() do
		if p:IsA("BasePart") then
			local root = p.Name == "HumanoidRootPart"
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.Massless = false, not root, not root, not root, root
			p.CastShadow = not root
			p.Color = Color3.fromHex(info.tints[1])
			p.Material = Enum.Material.SmoothPlastic
			p.Transparency = if root then 1 else info.clear or 0
			if not root then assert(p.CollisionFidelity == Enum.CollisionFidelity.Hull and p.HasSkinnedMesh, key .. " " .. p.Name) end
			for _, b in p:GetChildren() do if b:IsA("Bone") then assert(FACE[b.Name], b.Name) bones += 1 end end
			p.Parent = m
			parts += 1
		end
	end
	local hum = src:FindFirstChildOfClass("Humanoid")
	hum.AutomaticScalingEnabled = false
	hum.HipHeight = 2.64
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.NameDisplayDistance = 0
	hum.BreakJointsOnDeath, hum.RequiresNeck = false, false
	hum.Parent = m
	m.PrimaryPart = m.HumanoidRootPart
	m:SetAttribute("Character", key)
	assert(parts == 16, key .. " has " .. parts .. " parts")
	local joints = 0
	if info.glow then
		for _, d in m:GetDescendants() do
			if d:IsA("SurfaceAppearance") then
				local ok, e = pcall(function() d.EmissiveStrength, d.EmissiveTint = info.glow.strength, Color3.fromHex(info.glow.tint) end)
				if not ok then table.insert(notes, key .. " glow: " .. tostring(e)) end
			end
		end
	end
	for _, d in m:GetDescendants() do if d:IsA("Motor6D") then joints += 1 end end
	table.insert(notes, ("%s: %d parts, %d joints, %d face bones"):format(key, parts, joints, bones))
	table.insert(out, m)
end
local buf = Serialization:SerializeInstancesAsync(out)
return buffer.tostring(Encoding:Base64Encode(buf)), table.concat(notes, "\n")
