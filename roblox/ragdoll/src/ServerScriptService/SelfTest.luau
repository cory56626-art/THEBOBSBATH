--!strict
-- A physics self-test that runs in a real game server (the cloud test runner has no physics). Once per server, a
-- few seconds after the first player joins, it builds a hidden platform far from the map and puts test dummies
-- through the things that matter: standing, falling into a ragdoll, which way elbows and knees really bend, getting
-- up, fall damage, a big launch, crawling on two broken legs and the Grabber's lift. Each result goes to the
-- diagnostics log (tools/read_diag.luau). If the hinges turn out to bend the wrong way, it flips them for every
-- dummy made after (Ragdoll.FLIP).

local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Bones = require(RS:WaitForChild("Bones"))
local Ragdoll = require(script.Parent:WaitForChild("Ragdoll"))
local Dummies = require(script.Parent:WaitForChild("Dummies"))

local SelfTest = {}

local BASE = Vector3.new(3000, 200, 3000)

local function log(msg: string)
	print("[selftest] " .. msg)
	local add = _G.DiagAdd
	if type(add) == "function" then
		add("selftest", msg)
	end
end

local function f1(x: number): string
	return string.format("%.1f", x)
end

-- how far each part is from the lower torso at most (a body that came apart shows here)
local function spread(d: any): number
	local lt = d.rig.parts.LowerTorso
	local m = 0
	for _, p in d.rig.parts do
		m = math.max(m, (p.Position - lt.Position).Magnitude)
	end
	return m
end

local function wait(secs: number, every: (() -> ())?)
	local t0 = os.clock()
	while os.clock() - t0 < secs do
		RunService.Heartbeat:Wait()
		if every then
			every()
		end
	end
end

function SelfTest.run(markerDecal: string?)
	local folder = Instance.new("Folder")
	folder.Name = "SelfTest"
	folder.Parent = workspace
	local floor = Instance.new("Part")
	floor.Anchored = true
	floor.Size = Vector3.new(220, 4, 220)
	floor.CFrame = CFrame.new(BASE - Vector3.new(0, 2, 0))
	floor.Material = Enum.Material.Concrete
	floor.Parent = folder
	local dummyFolder = Instance.new("Folder")
	dummyFolder.Name = "Dummies"
	dummyFolder.Parent = folder
	local events = { hit = 0, bone = 0 }
	local dummies = Dummies.new({
		folder = dummyFolder,
		spawns = { CFrame.new(BASE) },
		zones = { { center = BASE, radius = 6 } },
		stock = 0,
		fx = function(kind)
			events[kind] = (events[kind] or 0) + 1
		end,
		reward = function() end,
		shove = function() end,
		markerDecal = markerDecal,
	})
	local running = true
	local worstDt = 0
	local conn = RunService.Heartbeat:Connect(function(dt)
		if running then
			worstDt = math.max(worstDt, dt)
			dummies:update(dt)
		end
	end)
	local ok, err = pcall(function()
		-- 1. standing
		local d = dummies:spawn(CFrame.new(BASE))
		assert(d, "spawn failed")
		wait(2)
		local up = d.hrp.CFrame.UpVector.Y
		log(("stand: hrp y=%s (ground %s), upright %.2f, state %s, hum %s"):format(f1(d.hrp.Position.Y - BASE.Y),
			"0", up, d.state, d.hum:GetState().Name))

		-- 2. drop into a ragdoll where it stands
		local maxSpeed = 0
		dummies:drop(d, 30)
		wait(2.5, function()
			for _, p in d.rig.parts do
				maxSpeed = math.max(maxSpeed, p.AssemblyLinearVelocity.Magnitude)
			end
		end)
		local ut = d.rig.parts.UpperTorso
		local limbCollide = d.rig.parts.LeftLowerLeg.CanCollide
		local lowest = math.huge
		for _, p in d.rig.parts do
			lowest = math.min(lowest, p.Position.Y - BASE.Y)
		end
		log(("drop: torso height %s, spread %s, max speed %s, limbs collide %s, lowest part %s, health %s"):format(
			f1(ut.Position.Y - BASE.Y), f1(spread(d)), f1(maxSpeed), tostring(limbCollide), f1(lowest), f1(d.body.health)))

		-- 3. which way the hinges bend: ask for elbows and knees at 90 degrees and see what happens
		local A = CFrame.Angles
		local pose = { LeftElbow = A(math.rad(90), 0, 0), RightElbow = A(math.rad(90), 0, 0),
			LeftKnee = A(math.rad(-90), 0, 0), RightKnee = A(math.rad(-90), 0, 0) }
		local t0 = os.clock()
		while os.clock() - t0 < 2 do
			d.downMin = os.clock() + 10
			Ragdoll.pose(d.rig, pose, 2)
			RunService.Heartbeat:Wait()
		end
		local function bend(upper: string, lower: string): (number, number)
			local u, l = d.rig.parts[upper], d.rig.parts[lower]
			local down = -l.CFrame.UpVector
			local loc = u.CFrame:VectorToObjectSpace(down)
			return -loc.Z, math.deg(math.acos(math.clamp(-loc.Y, -1, 1)))
		end
		local ef, ea = bend("LeftUpperArm", "LeftLowerArm")
		local kf, ka = bend("LeftUpperLeg", "LeftLowerLeg")
		local hingeL = d.rig.joints.LeftElbow.con :: HingeConstraint
		local kneeL = d.rig.joints.LeftKnee.con :: HingeConstraint
		log(("hinges: elbow forward %.2f (%s deg, hinge %s), knee forward %.2f (%s deg, hinge %s)"):format(ef, f1(ea),
			f1(hingeL.CurrentAngle), kf, f1(ka), f1(kneeL.CurrentAngle)))
		if ef < -0.3 or kf > 0.3 then
			log("hinges bend the wrong way: flipping them for new dummies")
			Ragdoll.FLIP = true
		elseif ea < 25 or ka < 25 then
			log("hinges barely bent: check the limits")
		end

		-- 4. getting up
		d.downMin = 0
		Ragdoll.pose(d.rig, nil, 0)
		local gotUp, stood = nil, nil
		t0 = os.clock()
		wait(7, function()
			if not gotUp and d.state == "getup" then
				gotUp = os.clock() - t0
			end
			if gotUp and not stood and d.state == "stand" then
				stood = os.clock() - t0
			end
		end)
		log(("get up: started %s, standing %s, upright %.2f, hrp y %s"):format(tostring(gotUp and f1(gotUp)),
			tostring(stood and f1(stood)), d.hrp.CFrame.UpVector.Y, f1(d.hrp.Position.Y - BASE.Y)))

		-- 5. a 40-stud fall
		local d2 = dummies:spawn(CFrame.new(BASE + Vector3.new(20, 40, 0)))
		assert(d2, "spawn 2 failed")
		d2.ignoreUntil = 0
		local hits0 = events.hit
		wait(4)
		log(("fall 40: health %s, broken [%s], impacts %d, state %s, awake %s"):format(f1(d2.body.health),
			table.concat(Bones.brokenList(d2.body), ","), events.hit - hits0, d2.state, tostring(Bones.awake(d2.body))))

		-- 6. a big launch
		local d3 = dummies:spawn(CFrame.new(BASE + Vector3.new(-40, 0, 40)))
		assert(d3, "spawn 3 failed")
		wait(1)
		local start = d3.hrp.Position
		local worst = 0
		dummies:drop(d3, 10)
		dummies:push(d3, Vector3.new(1, 0.6, 0).Unit, 150, d3.rig.parts.UpperTorso, d3.rig.parts.UpperTorso.Position)
		wait(3.5, function()
			worst = math.max(worst, spread(d3))
		end)
		local lt3 = d3.rig.parts.LowerTorso
		log(("launch 150: flew %s studs, worst spread %s, health %s, broken [%s]"):format(
			f1((Vector3.new(lt3.Position.X, 0, lt3.Position.Z) - Vector3.new(start.X, 0, start.Z)).Magnitude), f1(worst),
			f1(d3.body.health), table.concat(Bones.brokenList(d3.body), ",")))

		-- 7. crawling on two broken legs
		local d4 = dummies:spawn(CFrame.new(BASE + Vector3.new(0, 0, -50)))
		assert(d4, "spawn 4 failed")
		wait(1)
		Bones.hit(d4.body, "LeftUpperLeg", 200, "blunt")
		Bones.hit(d4.body, "RightLowerLeg", 200, "blunt")
		-- (200 a bone can kill: bring it back, awake and not bleeding, so only the legs are wrong with it)
		d4.body.alive = true
		d4.body.blood = 100
		d4.body.bleed = 0
		d4.body.health = 100
		d4.body.conscious = 100
		d4.body.outFor = 0
		d4.body.shock = 0
		dummies:publish(d4)
		dummies:drop(d4, 1)
		wait(2)
		local c0 = d4.rig.parts.UpperTorso.Position
		wait(8)
		local c1 = d4.rig.parts.UpperTorso.Position
		local prone = d4.rig.parts.UpperTorso.CFrame.LookVector.Y < -0.2
		log(("crawl: moved %s studs in 8 s, prone %s, mobility %s, spread %s"):format(
			f1((Vector3.new(c1.X, 0, c1.Z) - Vector3.new(c0.X, 0, c0.Z)).Magnitude), tostring(prone),
			Bones.mobility(d4.body), f1(spread(d4))))

		-- 8. the Grabber's pull: lift a dummy by its hand
		local d5 = dummies:spawn(CFrame.new(BASE + Vector3.new(40, 0, -40)))
		assert(d5, "spawn 5 failed")
		wait(1)
		dummies:drop(d5, 10)
		d5.heldBy = true
		local hand = d5.rig.parts.RightHand
		local a = Instance.new("Attachment")
		a.Parent = hand
		local ap = Instance.new("AlignPosition")
		ap.Mode = Enum.PositionAlignmentMode.OneAttachment
		ap.Attachment0 = a
		ap.MaxForce = 9000
		ap.Responsiveness = 28
		ap.MaxVelocity = 140
		ap.Position = hand.Position + Vector3.new(0, 10, 0)
		ap.Parent = hand
		wait(2)
		log(("grab: hand at %s (target %s), feet at %s, spread %s"):format(f1(hand.Position.Y - BASE.Y),
			f1(ap.Position.Y - BASE.Y), f1(d5.rig.parts.LeftFoot.Position.Y - BASE.Y), f1(spread(d5))))
		ap:Destroy()
		d5.heldBy = nil

		-- 9. cost
		local n = 0
		local t1 = os.clock()
		for _ = 1, 60 do
			local s = os.clock()
			dummies:update(1 / 60)
			n += os.clock() - s
			RunService.Heartbeat:Wait()
		end
		log(("cost: %d test dummies, update %.3f ms, worst frame %.1f ms, events %s"):format(#dummies.list, n / 60 * 1000,
			worstDt * 1000, (function()
				local parts = {}
				for k, v in events do
					table.insert(parts, k .. "=" .. v)
				end
				table.sort(parts)
				return table.concat(parts, " ")
			end)()))
		local _ = t1
	end)
	if not ok then
		log("FAILED: " .. tostring(err))
	end
	running = false
	conn:Disconnect()
	for _, d in table.clone(dummies.list) do
		dummies:remove(d)
	end
	folder:Destroy()
	log("done")
	local flush = _G.DiagFlush
	if type(flush) == "function" then
		task.spawn(flush)
	end
end

return SelfTest
