-- Drivers for both freight lifts, the lab puzzle and the violet jump chamber.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local V, C = Vector3.new, Color3.fromRGB
local ICE, AMBER = C(72,248,255), C(255,135,45)
local SiteControl = {}

local function rootOf(player)
	local c = player.Character
	local hum = c and c:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 then return c:FindFirstChild("HumanoidRootPart") end
	return nil
end

local function interact(prompt, callback)
	prompt.Triggered:Connect(function(player)
		local root = rootOf(player)
		if prompt.Enabled and root and (root.Position - prompt.Parent.Position).Magnitude <= prompt.MaxActivationDistance+2 then
			callback(player,root)
		end
	end)
end

local function reveal(wall)
	-- Move into the adjoining wall. Rooms stay open until the next server.
	TweenService:Create(wall, TweenInfo.new(1.25,Enum.EasingStyle.Sine,Enum.EasingDirection.InOut),
		{ CFrame = wall.CFrame + V(0,0,10.2) }):Play()
end

local function wireLift(lift, depth, notify, sound)
	local car, current, busy = lift.car, 1, false
	local top = car:GetPivot()
	local landings = { top, top - V(0,depth,0) }
	local function doors()
		for i, stop in lift.stops do
			local open = not busy and i == current
			stop.gate.CanCollide = not open
			stop.gate.CanQuery = not open
			stop.gate.Transparency = open and 1 or 0
			stop.lamp.Color = open and ICE or AMBER
			stop.prompt.Enabled = not busy and not open
		end
		lift.ride.Enabled = not busy
		lift.ride.ActionText = current == 1 and "Descend to B1" or "Return to surface"
	end
	doors()
	local function ride(player, calling)
		if busy then return end
		local start = landings[current]
		local destination = 3-current
		local riders = {}
		for _, p in Players:GetPlayers() do
			local root = rootOf(p)
			if not root then continue end
			local offset = start:ToObjectSpace(root.CFrame)
			local pos = offset.Position
			if pos.Y < 0 or pos.Y > 9.5 or math.abs(pos.Z) > 7 then continue end
			if pos.X > 5.9 and pos.X < 9 then
				notify(player,"Clear the lift doorway first")
				return
			end
			if pos.X >= -6.9 and pos.X <= 5.9 and not root.Anchored then
				riders[p] = { root = root, offset = offset }
			end
		end
		if not calling and not riders[player] then return end
		busy = true
		doors()
		sound(lift.floor.Position)
		-- A short, deterministic trip. Keep the exact rider offsets, including camera facing.
		-- Release only the original roots even if a rider resets during the trip.
		local ok, err = pcall(function()
			for _, r in riders do r.root.Anchored = true end
			local elapsed = 0
			repeat
				elapsed += RunService.Heartbeat:Wait()
				local t = math.min(elapsed/3.1,1)
				local cf = start:Lerp(landings[destination], t*t*(3-2*t))
				car:PivotTo(cf)
				for _, r in riders do
					if r.root.Parent then r.root.CFrame = cf * r.offset end
				end
			until elapsed >= 3.1
		end)
		if ok then current = destination else warn("Lift travel: "..tostring(err)) end
		car:PivotTo(landings[current])
		for _, r in riders do
			if r.root.Parent then
				r.root.CFrame = landings[current] * r.offset
				r.root.Anchored = false
				r.root.AssemblyLinearVelocity = V(0,0,0)
			end
		end
		busy = false
		doors()
		sound(lift.floor.Position)
	end
	interact(lift.ride,function(player) ride(player,false) end)
	for i, stop in lift.stops do
		interact(stop.prompt,function(player, root)
			if current ~= i and root.Position.X > stop.gate.Position.X then ride(player,true) end
		end)
	end
end

local function lowGravity()
	local fields, elapsed = {}, 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.1 then return end
		elapsed = 0
		local inside = {}
		for _, p in Players:GetPlayers() do
			local root = rootOf(p)
			if not root then continue end
			local v = root.Position
			if v.X <= -129.4 or v.X >= -105 or v.Z <= -43 or v.Z >= -4.5 or v.Y < -32 or v.Y > -17 then continue end
			inside[root] = true
			if not fields[root] then
				local anchor = Instance.new("Attachment")
				anchor.Name, anchor.Parent = "GravityLab", root
				local force = Instance.new("VectorForce")
				force.Attachment0 = anchor
				force.ApplyAtCenterOfMass = true
				force.RelativeTo = Enum.ActuatorRelativeTo.World
				force.Parent = anchor
				fields[root] = force
			end
			local mass = root.AssemblyMass
			fields[root].Force = V(0,mass < math.huge and mass*workspace.Gravity*0.75 or 0,0)
		end
		for root, force in fields do
			if inside[root] then continue end
			if force.Parent then force.Parent:Destroy() end
			fields[root] = nil
		end
	end)
end

function SiteControl.wire(site, notify, fx)
	local function sound(pos) fx("facility", { pos = pos }) end
	for _, lift in site.lifts do wireLift(lift,site.depth,notify,sound) end
	local count = 0
	for _, switch in site.switches do
		interact(switch.prompt,function(player)
			switch.prompt.Enabled = false
			switch.lamp.Color, switch.lamp.PointLight.Color = ICE, ICE
			count += 1
			sound(switch.lamp.Position)
			if count == #site.switches then
				site.counter.Text, site.counter.TextColor3 = "LOW GRAVITY", ICE
				reveal(site.doors[1])
				for _, p in Players:GetPlayers() do notify(p,"Gravity lab open  •  Lift A, level B1") end
			else
				site.counter.Text = count.." / 3   •   RELAYS"
				notify(player,"Relay "..count.." of 3  •  Look for violet lights on B1")
			end
		end)
	end
	interact(site.secret,function(player)
		site.secret.Enabled = false
		reveal(site.doors[2])
		sound(site.secret.Parent.Position)
		notify(player,"Hidden records room found")
	end)
	interact(site.recall,function(player, root)
		if not site.secret.Enabled and root.Position.X > -126 then
			player.Character:PivotTo(CFrame.new(0,5,132))
		end
	end)
	lowGravity()
end

return SiteControl
