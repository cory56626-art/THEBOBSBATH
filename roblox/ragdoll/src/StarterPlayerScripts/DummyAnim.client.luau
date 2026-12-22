--!strict
-- Moves the dummies that are on their feet, every frame, on each client. How they move is all in Moves (the server runs the
-- same code for its hitboxes, from the same facts); this feeds it: what the server publishes, the hits as they come in, who
-- they're looking at. When a dummy is down it's a physical ragdoll (the server runs that) and nothing here touches it.
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")

local FxRemote = RS:WaitForChild("Net"):WaitForChild("Fx") :: RemoteEvent
local Moves = require(RS:WaitForChild("Moves"))
local Sfx = require(RS:WaitForChild("Sfx"))
local Gaze = require(script.Parent:WaitForChild("Gaze"))
local STEPS = { "Step1", "Step2", "Step3", "Step4" }
local folder = workspace:WaitForChild("Dummies")

type Rig = {
	model: Model,
	hrp: BasePart,
	mover: Moves.Mover,
	near: boolean, -- close enough to hear its feet
	wait: number, -- frames to skip (far away)
	owed: number, -- time not moved yet
}
local rigs: { [Model]: Rig } = {}

local function track(m: Instance)
	if not m:IsA("Model") or rigs[m] then
		return
	end
	local hrp = m:WaitForChild("HumanoidRootPart", 5) :: BasePart?
	if not hrp then
		return
	end
	local motors: { [string]: Motor6D } = {}
	local parts: { [string]: BasePart } = {}
	for joint, name in Moves.JOINTS do
		local part = m:WaitForChild(name, 5)
		local mo = part and part:WaitForChild(joint, 5)
		if part and mo and mo:IsA("Motor6D") then
			motors[joint], parts[name] = mo, part :: BasePart
		end
	end
	local mover = Moves.new(hrp, motors, parts, Moves.seedOf(m.Name))
	Moves.read(mover.facts, m)
	rigs[m] = { model = m, hrp = hrp, mover = mover, near = false, wait = 0, owed = 0 }
	m.AttributeChanged:Connect(function(name)
		if name == "Stride" then
			Moves.sync(mover, m:GetAttribute("Stride") or 0)
		else
			Moves.read(mover.facts, m)
		end
	end)
end

folder.ChildAdded:Connect(function(m)
	task.spawn(track, m)
end)
folder.ChildRemoved:Connect(function(m)
	rigs[m :: Model] = nil
end)
for _, m in folder:GetChildren() do
	task.spawn(track, m)
end

FxRemote.OnClientEvent:Connect(function(kind: string, info: any)
	local r = type(info) == "table" and info.model and rigs[info.model]
	if not r then
		return
	end
	local now = workspace:GetServerTimeNow()
	if kind == "getup" and type(info.blend) == "table" then
		Moves.rise(r.mover, info.blend, info.prone == true, if type(info.dur) == "number" then math.clamp(info.dur, 0.8, 4) else 1.7, now)
		-- show the lying pose straight away, before the next frame
		Moves.apply(r.mover, info.blend, 0)
	elseif kind == "stagger" then
		Moves.thrown(r.mover, info.dir, info.power, info.side, now)
	elseif kind == "hit" and info.part and info.power then
		Moves.struck(r.mover, info.part, info.pos, info.dir, info.power, info.amount, now)
	end
end)

-- a heel lands at 0 (right) and 0.5 (left) of the stride
local function footsteps(r: Rig, before: number)
	local g = r.mover.gait
	local after = g.phase
	if g.move < 0.5 or math.abs(after - before) < 1e-4 then
		return
	end
	local side = if math.abs(after - before) > 0.5 then "Right" elseif (before < 0.5) ~= (after < 0.5) then "Left" else nil
	local foot = side and r.mover.parts[side .. "Foot"]
	if foot then
		local dragged = r.mover.facts.limp == side
		Sfx.play("World", STEPS[math.random(#STEPS)], foot, {
			volume = (if dragged then 0.18 else 0.3) * math.clamp(g.speed / 6, 0.5, 1.4),
			pitch = (if dragged then 0.8 else 1) * (0.92 + math.random() * 0.16), range = 45, minRange = 4 })
	end
end

local animated = 0
RunService.PreSimulation:Connect(function(dt)
	local cam = workspace.CurrentCamera
	local eye = cam and cam.CFrame.Position or Vector3.zero
	local now = workspace:GetServerTimeNow()
	animated = 0
	for m, r in rigs do
		if not m.Parent then
			rigs[m] = nil
			continue
		end
		local mover = r.mover
		local state = mover.facts.state
		if state ~= "stand" and state ~= "getup" and state ~= "ride" then
			if state == "dead" then
				mover.getup = nil
			end
			continue
		end
		-- far away dummies move less often
		local dist = (r.hrp.Position - eye).Magnitude
		r.owed += dt
		r.wait -= 1
		if r.wait > 0 or dist > 300 then
			continue
		end
		r.wait = if dist < 110 then 0 elseif dist < 190 then 2 else 3
		animated += 1
		r.near = dist < 45
		local who = Gaze[m]
		mover.facts.gaze = if who and who.Parent then who.Position else nil
		local before = mover.gait.phase
		local step = math.min(r.owed, 0.1)
		r.owed = 0
		Moves.apply(mover, Moves.pose(mover, now, step), step)
		if r.near then
			footsteps(r, before)
		end
	end
end)

_G.DummyAnimStatus = function(): string
	local n = 0
	for _ in rigs do
		n += 1
	end
	return string.format("anim rigs=%d animated=%d", n, animated)
end
