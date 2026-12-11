-- Draws the Pacer from the server's state (15 updates a second, shown 0.12 s behind and smoothed in between),
-- animates it, and makes it heard:
--   footsteps  very loud, heavy, heard across half the level; they shake your view when it's close.
--              While it stalks or waits in ambush there are none at all.
--   click      the pull-chain click when it starts stalking you
--   buzz       the bulb's electric buzz, louder as it gets brighter
--   slam       hitting a wall at speed
--   kill       the strings coil round someone and lift them

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local C = require(RS:WaitForChild("PacerConfig"))
local PacerRig = require(RS:WaitForChild("PacerRig"))
local Sfx = require(RS:WaitForChild("Sfx"))
local State = require(script.Parent:WaitForChild("ClientState"))
local net = RS:WaitForChild("PacerNet")
local StateEv = net:WaitForChild("State")
local EventEv = net:WaitForChild("Event")

local player = Players.LocalPlayer
local STATES = string.split(RS:GetAttribute("PacerStates") or "wander", ",")
local DELAY = 0.12

local rig: any = nil
local stepCost, stepWorst = 0, 0
_G.PacerViewStatus = function(): string
	if not rig then
		return "pacer: waiting for its model"
	end
	local line = ("pacer: %s, rig %.2f ms worst %.2f ms, %d parts"):format(State.pacerState or "?", stepCost * 1000,
		stepWorst * 1000, #rig.list)
	stepWorst = 0
	return line
end
local template = RS:WaitForChild("PacerModel", 30)
if not template then
	warn("[Pacer] no model after 30 s; still waiting")
	template = RS:WaitForChild("PacerModel", math.huge)
end
rig = PacerRig.build(template :: Model)
local buf: { any } = {}
local kill: any = nil -- { id, untilT }
local check: any = nil -- { pos, untilT }
local slamNow = false

StateEv.OnClientEvent:Connect(function(_now, x, z, look, head, speed, code, stage, silent)
	table.insert(buf, {
		t = os.clock(), x = x, z = z, look = look, head = head, speed = speed, state = STATES[code] or "wander",
		stage = stage, silent = silent,
	})
	while #buf > 30 do
		table.remove(buf, 1)
	end
end)

local function cabinetPart(idx: number): BasePart?
	local level = workspace:FindFirstChild("Level")
	local cabs = level and level:FindFirstChild("Cabinets")
	if not cabs then
		return nil
	end
	for _, m in cabs:GetChildren() do
		if m:GetAttribute("Cell") == idx then
			local door = m:FindFirstChild("Door")
			return door and door:FindFirstChild("Handle") :: BasePart? or m:FindFirstChildWhichIsA("BasePart")
		end
	end
	return nil
end

local function victimPos(id: number): Vector3?
	local char: Model? = nil
	if id < 0 then
		-- one of the helper bots
		local folder = workspace:FindFirstChild("Bots")
		for _, m in if folder then folder:GetChildren() else {} do
			if m:GetAttribute("BotId") == id then
				char = m :: Model
			end
		end
	else
		local p = Players:GetPlayerByUserId(id)
		char = p and p.Character
	end
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	return hrp and hrp.Position
end

EventEv.OnClientEvent:Connect(function(e: any)
	local bulb = rig.P.Bulb
	if e.kind == "click" then
		Sfx.play("Pacer", "Click", bulb, { volume = 1.6, range = 150, minRange = 14 })
		rig.flick = 0.25
	elseif e.kind == "slam" then
		Sfx.at("Pacer", "Slam", Vector3.new(e.x, 4, e.z), { volume = 3, range = 260, minRange = 24 })
		slamNow = true
		rig.glitch = 0.3
	elseif e.kind == "spotted" then
		Sfx.play("Pacer", "Zap", bulb, { volume = 2, range = 140, minRange = 16 })
		if e.id == player.UserId then
			Sfx.play("World", "Spotted", nil, { volume = 0.9 })
		end
	elseif e.kind == "check" then
		local p = cabinetPart(e.cab)
		if p then
			check = { pos = p.Position, untilT = os.clock() + C.CHECK_TIME + 0.5 }
			Sfx.play("Pacer", "Chain1", bulb, { volume = 1.4, range = 90 })
		end
	elseif e.kind == "opened" then
		local p = cabinetPart(e.cab)
		if p then
			Sfx.at("World", "DoorRip", p.Position, { volume = 2.2, range = 140, minRange = 12 })
		end
	elseif e.kind == "door" then
		local p = cabinetPart(e.cab)
		if p then
			Sfx.at("World", if e.open then "DoorOpen" else "DoorClose", p.Position, { volume = 1.1, range = 70 })
		end
	elseif e.kind == "kill" then
		kill = { id = e.id, untilT = os.clock() + C.KILL_TIME, pos = Vector3.new(e.x, 3, e.z) }
		Sfx.play("Pacer", "Grab", bulb, { volume = 2.5, range = 160, minRange = 16 })
		Sfx.play("Pacer", "Sting", bulb, { volume = 3, range = 220, minRange = 20 })
	end
end)

-- the bulb's buzz follows it around
local buzz = Sfx.loop("Pacer", "Buzz", rig.P.Bulb, { volume = 0.5, range = 50, minRange = 6 })
local drone = Sfx.loop("World", "Drone", nil, { volume = 0 })

local function sample(at: number): any?
	if #buf == 0 then
		return nil
	end
	if at <= buf[1].t then
		return buf[1]
	end
	for i = #buf - 1, 1, -1 do
		local a, b = buf[i], buf[i + 1]
		if at >= a.t then
			local f = math.clamp((at - a.t) / math.max(b.t - a.t, 1e-3), 0, 1.3)
			local dl = (b.look - a.look + math.pi) % (2 * math.pi) - math.pi
			return {
				x = a.x + (b.x - a.x) * f, z = a.z + (b.z - a.z) * f, look = a.look + dl * f,
				head = a.head + (b.head - a.head) * f, speed = a.speed + (b.speed - a.speed) * f, state = b.state,
				stage = b.stage, silent = b.silent,
			}
		end
	end
	return buf[#buf]
end

local stepN = 0
local chainAt = 0
RunService.RenderStepped:Connect(function(dt: number)
	local now = os.clock()
	local s = sample(now - DELAY)
	if not s then
		return
	end
	local pos = Vector3.new(s.x, 0, s.z)
	local st: any = { pos = pos, look = s.look, head = s.head, speed = s.speed, state = s.state, stage = s.stage }
	if slamNow then
		st.slam = true
		slamNow = false
	end
	if kill then
		if now > kill.untilT then
			kill = nil
		else
			local vp = victimPos(kill.id)
			kill.pos = vp or kill.pos
			st.kill = kill.pos
			st.state = "kill"
		end
	end
	if check then
		if now > check.untilT then
			check = nil
		else
			st.check = check.pos
		end
	end
	local t0 = os.clock()
	local foot = PacerRig.step(rig, math.min(dt, 0.05), st)
	local took = os.clock() - t0
	stepCost += (took - stepCost) * 0.05
	stepWorst = math.max(stepWorst, took)

	-- where it is, for the other scripts
	local cam = workspace.CurrentCamera
	local me = cam.CFrame.Position
	State.pacerPos = pos
	State.pacerDist = (Vector3.new(me.X, 0, me.Z) - pos).Magnitude
	State.pacerState = s.state
	State.pacerStage = s.stage
	State.pacerSilent = s.silent
	State.pacerLook = s.look
	State.bulbPos = PacerRig.bulbPosition(rig)
	State.pacerModel = rig.model

	-- footsteps: heavy, loud, a long way; none at all while it's silent
	if foot and not s.silent and s.speed > 1 then
		stepN += 1
		local fp = rig.footAt[foot] + Vector3.new(0, 0.3, 0)
		local run = s.speed > 20
		local name = if run then "Run" .. (stepN % 3 + 1) else "Step" .. (stepN % 4 + 1)
		local loud = 2.6 + math.min(s.speed, 54) / 54 * 1.6
		Sfx.at("Pacer", name, fp, { volume = loud, range = 340, minRange = 26, pitch = 0.93 + math.random() * 0.12 })
		local d = State.pacerDist
		if d < 90 then
			State.shake += (1 - d / 90) ^ 2 * (0.35 + s.speed / 54 * 0.9)
		end
	end
	-- the strings rattle when it runs
	if s.speed > 26 and now >= chainAt and not s.silent then
		chainAt = now + 0.45 + math.random() * 0.3
		Sfx.play("Pacer", if math.random() < 0.5 then "Chain1" else "Chain2", rig.P.LCap, { volume = 0.9, range = 70 })
	end
	if buzz then
		local b = if s.state == "chase" or s.state == "hunt" then 0.9 + 0.15 * s.stage elseif s.silent then 0.15 else 0.45
		buzz.Volume += (b - buzz.Volume) * math.min(1, dt * 4)
		buzz.PlaybackSpeed = 1 + 0.04 * s.stage
	end
	if drone then
		local want = if (s.state == "chase" or s.state == "hunt") and State.pacerDist < 140 then 0.35 + 0.12 * s.stage else 0
		drone.Volume += (want - drone.Volume) * math.min(1, dt * (if want > 0 then 3 else 0.8))
	end
end)

-- camera shake (after the camera has been placed for this frame)
RunService:BindToRenderStep("PacerShake", Enum.RenderPriority.Camera.Value + 1, function(dt: number)
	local k = State.shake
	if k > 0.001 then
		local cam = workspace.CurrentCamera
		local a = math.min(k, 1.2) * 0.012
		cam.CFrame *= CFrame.Angles((math.random() - 0.5) * a, (math.random() - 0.5) * a, (math.random() - 0.5) * a * 0.6)
		State.shake = k * math.exp(-dt * 9)
	end
end)
