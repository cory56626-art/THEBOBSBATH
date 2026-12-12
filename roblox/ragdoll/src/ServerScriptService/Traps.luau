--!strict
-- The things in the yard that hurt dummies: the cannon, the wrecking ball, the trampoline, the launch pad, the
-- sweeper arm, the lifts up the tower and the stairs, the crash sled and the dummy dispenser.
--   Traps.wire(map, ctx)   ctx = { dummies, fx, reward }
-- Whoever sets a trap off is credited with what it does to the dummies it catches.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Traps = {}

local function dummyNear(dummies: any, pos: Vector3, within: number, standing: boolean?): any?
	local best, bd = nil, within
	for _, d in dummies.list do
		if d.state ~= "dead" and not d.heldBy and (not standing or d.state == "stand") then
			local dist = (d.hrp.Position - pos).Magnitude
			if dist < bd then
				best, bd = d, dist
			end
		end
	end
	return best
end

local function claim(d: any, player: Player?, weapon: string)
	if player then
		d.attacker = player
		d.attackerWeapon = weapon
		d.attackerAt = os.clock()
	end
end

-- throw a whole dummy (every part) at a velocity
local K = require(game:GetService("ReplicatedStorage"):WaitForChild("Physics")).K

-- (vel is as tuned at gravity 75: K scales it so the dummy flies as high as it did)
local function launch(dummies: any, d: any, vel: Vector3, spin: number?)
	dummies:drop(d, 2)
	d.ignoreUntil = os.clock() + 0.25
	for _, p in d.rig.parts do
		p.AssemblyLinearVelocity = vel * K
		if spin then
			p.AssemblyAngularVelocity = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * spin
		end
	end
end

function Traps.wire(map: any, ctx: any)
	local dummies = ctx.dummies
	local t = map.traps
	local cooldown: { [any]: number } = {}
	local function ready(key: any, secs: number): boolean
		local now = os.clock()
		if now < (cooldown[key] or 0) then
			return false
		end
		cooldown[key] = now + secs
		return true
	end

	-- dispenser: a new dummy walks out
	t.dispenser.prompt.Triggered:Connect(function(player)
		if not ready(player, 2.5) then
			return
		end
		local d = dummies:spawn(t.dispenser.at)
		if not d then
			ctx.notify(player, "There are too many dummies already.")
		end
	end)

	-- the cannon: loads the nearest standing dummy (or a fresh one) and fires it at the wall
	local cn = t.cannon
	local loading = false
	cn.prompt.Triggered:Connect(function(player)
		if loading then
			return
		end
		loading = true
		cn.prompt.Enabled = false
		local d = dummyNear(dummies, cn.plinth.Position, 40, true)
		if d then
			d.model:PivotTo(cn.muzzle * CFrame.new(0, 0, 2))
		else
			d = dummies:spawn(cn.muzzle * CFrame.new(0, -3, 2))
		end
		if d then
			d.hum.WalkSpeed = 0
			d.ignoreUntil = os.clock() + 2
			ctx.fx("cannonLoad", { pos = cn.muzzle.Position })
			task.wait(1.1)
			if d.model.Parent then
				d.model:PivotTo(cn.muzzle)
				claim(d, player, "cannon")
				launch(dummies, d, cn.muzzle.LookVector * (cn.speed + math.random(-6, 6)), 4)
				ctx.fx("cannonFire", { pos = cn.muzzle.Position, dir = cn.muzzle.LookVector })
				ctx.reward(player, "cannon", { "cannon" })
			end
		else
			ctx.notify(player, "No dummy to load.")
		end
		task.wait(1.5)
		cn.prompt.Enabled = true
		loading = false
	end)

	-- the wrecking ball: let go, it swings through, then it's winched back up
	local wb = t.wreck
	local ball: BasePart = wb.ball
	local releaser: Player? = nil
	local swinging = false
	local hitAt: { [any]: number } = {}
	wb.prompt.Triggered:Connect(function(player)
		if swinging then
			return
		end
		swinging = true
		releaser = player
		wb.prompt.Enabled = false
		table.clear(hitAt)
		ball.Anchored = false
		pcall(function()
			ball:SetNetworkOwner(nil)
		end)
		ctx.fx("release", { pos = ball.Position })
		task.wait(10)
		ball.Anchored = true
		ball.AssemblyLinearVelocity = Vector3.zero
		local tw = TweenService:Create(ball, TweenInfo.new(3, Enum.EasingStyle.Sine), { CFrame = wb.hold })
		tw:Play()
		tw.Completed:Wait()
		swinging = false
		releaser = nil
		wb.prompt.Enabled = true
	end)
	ball.Touched:Connect(function(other)
		if ball.Anchored then
			return
		end
		local d = dummies:find(other)
		if not d or not d.rig.parts[other.Name] then
			return
		end
		local speed = ball.AssemblyLinearVelocity.Magnitude
		if speed < 15 or os.clock() < (hitAt[d] or 0) then
			return
		end
		local first = hitAt[d] == nil
		hitAt[d] = os.clock() + 0.6
		claim(d, releaser, "wreck")
		dummies:hit(d, other, speed * 0.85, "impact", ball.AssemblyLinearVelocity.Unit, speed * 0.6, other.Position,
			releaser, "wreck")
		if first and releaser then
			ctx.reward(releaser, "wreck", { "wreck" })
		end
	end)

	-- the sweeper: on by default; anyone can stop or start it
	local sw = t.sweeper
	local on = true
	sw.prompt.Triggered:Connect(function()
		on = not on
		sw.hinge.AngularVelocity = if on then 0.8 else 0
		sw.prompt.ActionText = if on then "Stop" else "Start"
	end)
	pcall(function()
		sw.arm:SetNetworkOwner(nil)
	end)
	local sweptAt: { [any]: number } = {}
	sw.arm.Touched:Connect(function(other)
		local d = dummies:find(other)
		if not d or not d.rig.parts[other.Name] or os.clock() < (sweptAt[d] or 0) then
			return
		end
		sweptAt[d] = os.clock() + 1.5
		local v = sw.arm:GetVelocityAtPosition(other.Position)
		if v.Magnitude < 3 then
			return
		end
		dummies:hit(d, other, 10 + v.Magnitude * 0.8, "blunt", (v.Unit + Vector3.new(0, 0.5, 0)).Unit, 30 + v.Magnitude,
			other.Position, nil, "sweeper")
	end)

	-- trampoline and launch pad: dummies are thrown up; players bounce on their own clients
	local tr = t.trampoline
	local bounced: { [any]: number } = {}
	tr.bed.Touched:Connect(function(other)
		local d = dummies:find(other)
		if not d or os.clock() < (bounced[d] or 0) then
			return
		end
		bounced[d] = os.clock() + 0.5
		local v = d.hrp.AssemblyLinearVelocity
		local up = math.clamp(math.abs(v.Y) * 0.9, 62, 95)
		launch(dummies, d, Vector3.new(v.X * 0.6 + math.random(-6, 6), up, v.Z * 0.6 + math.random(-6, 6)), 3)
		ctx.fx("boing", { pos = tr.center })
		if d.attacker and os.clock() - d.attackerAt < 12 then
			ctx.reward(d.attacker, "launch", { "trampoline" })
		end
	end)
	local pad = t.pad
	local padAt: { [any]: number } = {}
	pad.part.Touched:Connect(function(other)
		local d = dummies:find(other)
		if not d or os.clock() < (padAt[d] or 0) then
			return
		end
		padAt[d] = os.clock() + 2
		launch(dummies, d, pad.launch + Vector3.new(math.random(-5, 5), 0, math.random(-5, 5)), 5)
		ctx.fx("pad", { pos = pad.part.Position })
		if d.attacker and os.clock() - d.attackerAt < 12 then
			ctx.reward(d.attacker, "launch", { "pad" })
		end
	end)

	-- lifts: ride up, or send the nearest dummy (or a fresh one) to the top
	for _, lift in { t.tower, t.stairs } do
		lift.ride.Triggered:Connect(function(player)
			local c = player.Character
			if c then
				c:PivotTo(lift.top * CFrame.new(0, 3.5, 0))
			end
		end)
		lift.send.Triggered:Connect(function(player)
			if not ready(lift, 1.5) then
				return
			end
			local box = (lift.send.Parent :: BasePart).Position
			local d = dummyNear(dummies, box, 35, true)
			local at = lift.board or lift.top
			if d then
				d.model:PivotTo(at * CFrame.new(0, d.hum.HipHeight + d.hrp.Size.Y / 2 + 0.2, 0))
				d.hum:Move(Vector3.zero)
				d.goal = nil
				d.goalAt = os.clock() + 6
			else
				d = dummies:spawn(at)
			end
			if d then
				d.ignoreUntil = os.clock() + 0.5
				d.hrpPrev = Vector3.zero
				claim(d, player, "lift")
				ctx.notify(player, "A dummy is waiting at the top.")
			end
		end)
	end

	-- the crash sled: a dummy is strapped on, the sled runs up the rail and stops dead at the buffers; the dummy
	-- doesn't. The sled is driven by its prismatic joint's motor (physics, so every client sees it move smoothly).
	local sl = t.sled
	if sl then
		local sledPart: BasePart = sl.sled
		local slide: PrismaticConstraint = sl.slide
		local SPEED = 135
		pcall(function()
			sledPart:SetNetworkOwner(nil)
		end)
		local function travelled(): number
			return sl.start.Position.Z - sledPart.Position.Z
		end
		local busy = false
		sl.prompt.Triggered:Connect(function(player)
			if busy then
				return
			end
			busy = true
			sl.prompt.Enabled = false
			local ok, err = pcall(function()
				local d = dummyNear(dummies, sledPart.Position, 45, true)
				if not d then
					d = dummies:spawn(CFrame.new(sledPart.Position + Vector3.new(6, 0, 0)))
				end
				if not d then
					ctx.notify(player, "No dummy to strap in.")
					return
				end
				-- onto the deck, facing the barrier
				local now = os.clock()
				d.goal = nil
				d.goalAt = now + 15
				d.angryAt = nil
				d.ignoreUntil = now + 15
				d.hum.WalkSpeed = 0
				d.hum:Move(Vector3.zero)
				local standY = d.hum.HipHeight + d.hrp.Size.Y / 2
				d.model:PivotTo(CFrame.new(sledPart.Position + Vector3.new(0, 0.4 + standY, 0.7)))
				for _, p in d.rig.parts do
					p.AssemblyLinearVelocity = Vector3.zero
				end
				dummies:setState(d, "ride")
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = sledPart
				weld.Part1 = d.hrp
				weld.Parent = sledPart
				pcall(function()
					sledPart:SetNetworkOwner(nil)
				end)
				claim(d, player, "sled")
				ctx.fx("cannonLoad", { pos = sledPart.Position })
				task.wait(0.9)
				ctx.fx("sledGo", { pos = sledPart.Position })
				slide.Velocity = SPEED
				local t0 = os.clock()
				while os.clock() - t0 < 9 do
					RunService.Heartbeat:Wait()
					if travelled() >= sl.length - 3 or not d.model.Parent then
						break
					end
				end
				-- the stop: the sled hits the buffers, the dummy carries on
				local speed = math.max(-sledPart.AssemblyLinearVelocity.Z, 30)
				weld:Destroy()
				slide.Velocity = 0
				if d.model.Parent then
					if d.state == "ride" then
						dummies:setState(d, "stand")
					end
					d.ignoreUntil = 0
					launch(dummies, d, Vector3.new(math.random(-3, 3), 6, -speed), 1.5)
					ctx.reward(player, "launch", { "sled" })
				end
				ctx.fx("sledStop", { pos = sledPart.Position, speed = speed })
			end)
			if not ok then
				warn("crash sled: " .. tostring(err))
			end
			-- winch it back
			task.wait(2.5)
			slide.Velocity = -30
			local t1 = os.clock()
			while travelled() > 0.6 and os.clock() - t1 < 15 do
				RunService.Heartbeat:Wait()
			end
			slide.Velocity = 0
			sl.prompt.Enabled = true
			busy = false
		end)
	end
	local _ = Players
end

return Traps
