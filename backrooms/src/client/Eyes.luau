--!strict
-- You are holding the camera.  It breathes with your hands, jumps when his feet land close by, and when he gets you it shows all of it.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Beat = require(Shared:WaitForChild("Beat"))
local Pace = require(Shared:WaitForChild("Pace"))
local Clip = require(Shared:WaitForChild("Clip"))
local Place = require(Shared:WaitForChild("Place"))

local Eyes = {}
local M = 3
local clean: CFrame? = nil
local bob, bobAmount = 0, 0
Eyes.fov = 66
Eyes.back = 0 -- how far you have turned to look behind you: 0 ahead, 1 straight back.  Your legs keep going the way they went

local function ss(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function drift(t: number, seed: number): number
	return math.noise(t * 0.55, seed) * 1.3
end

-- put the camera back where the game's own camera left it, before that one moves again
function Eyes.before(cam: Camera)
	if clean and cam.CameraType == Enum.CameraType.Custom then cam.CFrame = clean end
end
function Eyes.forget() clean, Eyes.back = nil, 0 end
-- once a frame.  on: you want to see what is behind you
function Eyes.look(dt: number, on: boolean)
	Eyes.back = math.clamp(Eyes.back + (on and dt or -dt) / 0.2, 0, 1)
end
-- look that way, level
function Eyes.face(cam: Camera, yaw: number)
	clean = CFrame.new(cam.CFrame.Position) * CFrame.Angles(0, yaw, 0)
	cam.CFrame = clean :: CFrame
end

-- the floor jumps with each of his steps
local HARD: { [string]: number } = { run = 1, prowl = 0.32, walk = 0.28 }
local function thump(mode: string, age: number, d: number, from: number?): number
	if not HARD[mode] then return 0 end
	local b = Beat[mode]
	local at = Beat.at(mode, age, from)
	local s = 0
	for _, c in b.steps do
		local a = (at - c) % b.length
		if a < 0.4 then s += math.exp(-a / 0.075) * math.sin(2 * math.pi * 9 * a) end
	end
	return s * math.clamp(4 / math.max(1.4, d / M), 0, 1.6) * HARD[mode] * (d < 90 and 1 or 0)
end

function Eyes.after(cam: Camera, dt: number, now: number, speed: number, mode: string, age: number, hx: number, hz: number, from: number?)
	clean = cam.CFrame
	local p = cam.CFrame.Position
	local d = math.sqrt((hx - p.X) ^ 2 + (hz - p.Z) ^ 2)
	local j = thump(mode, age, d, from)
	bobAmount += ((speed > 1.5 and (speed > Pace.loud and 1 or 0.42) or 0) - bobAmount) * (1 - math.exp(-dt * 7))
	bob += dt * (speed > Pace.loud and 10.5 or 7.5)
	local up, side = math.sin(bob * 2) * 0.075 * bobAmount, math.sin(bob) * 0.06 * bobAmount
	if Eyes.back > 1e-3 then
		-- over your right shoulder, and level: up and down stay as they were
		cam.CFrame = CFrame.new(p) * CFrame.Angles(0, -math.pi * ss(Eyes.back), 0) * cam.CFrame.Rotation
	end
	cam.CFrame = cam.CFrame
		* CFrame.new(side, up - j * 0.05, 0)
		* CFrame.Angles(
			drift(now, 1) * 0.008 + math.sin(bob * 2 + 0.6) * 0.006 * bobAmount - j * 0.013,
			drift(now, 20) * 0.008 + math.sin(bob + 0.4) * 0.007 * bobAmount,
			drift(now, 40) * 0.006 - math.sin(bob) * 0.011 * bobAmount + j * 0.004
		)
	local want = Eyes.fov + (speed > Pace.loud and 5 or 0)
	cam.FieldOfView += (want - cam.FieldOfView) * (1 - math.exp(-dt * 6))
end

-- THE END.  It is all still being filmed.
local way = require(Shared:WaitForChild("Clips"):WaitForChild("kill") :: ModuleScript).lens
local FLY = 0.66 -- seconds the camera tumbles
-- where the camera is while he has you, u seconds after the touch
function Eyes.lens(plan: any, u: number): CFrame
	local f = math.clamp(u * 60, 0, #way / 3 - 1.001)
	local i = math.floor(f)
	f -= i
	local function k(n: number): number return way[i * 3 + n] + (way[i * 3 + 3 + n] - way[i * 3 + n]) * f end
	return CFrame.new(plan.x, 0, plan.z) * CFrame.Angles(0, plan.yaw, 0) * CFrame.new(-k(2), k(3), -k(1))
end

-- torn off the floor, his face, and down
function Eyes.held(cam: Camera, plan: any, from: CFrame, u: number, now: number, head: Vector3)
	local at = Eyes.lens(plan, u)
	-- he brings you closer.  And closer
	local near = ss((u - 0.35) / 1.1) * (1 - ss((u - 1.66) / 0.14))
	local before = head + Vector3.new(-math.sin(plan.yaw) * 1.75, 0.05, -math.cos(plan.yaw) * 1.75)
	at = CFrame.new(at.Position:Lerp(before, near * 0.94))
	-- wild while he lifts you.  Then nothing moves at all
	local wild = math.exp(-((u - 0.34) / 0.24) ^ 2) + 1.3 * math.exp(-u / 0.07)
	local still = 0.1 + 0.25 * ss((u - 1.05) / 0.5)
	local function shake(seed: number): number return math.noise(now * 9, seed) * wild + math.noise(now * 13, seed) * still * 0.12 end
	local p = at.Position + Vector3.new(shake(3), shake(13), shake(23)) * 0.55
	local view = CFrame.lookAt(p, head + Vector3.new(0, 0.12, 0)) * CFrame.Angles(shake(33) * 0.16, shake(43) * 0.16, shake(53) * 0.5 + 0.10 * ss((u - 0.5) / 0.8) - 0.16 * ss((u - 1.62) / 0.3))
	local w = ss(u / 0.15)
	cam.CFrame = w < 1 and from:Lerp(view, w) or view
	cam.FieldOfView = 66 - 9 * ss((u - 0.75) / 0.8) + 22 * ss((u - 1.78) / 0.2)
end

-- on the carpet, on its side a little, pointing down the hall.  clip, age, from: what his feet do
function Eyes.lying(cam: Camera, plan: any, u: number, clip: string, age: number, from: number?, d: number)
	local t = u - 2 -- since the floor
	local lean = (math.floor(plan.x * 7 + plan.z * 3) % 2 == 0 and 1 or -1) * math.rad(10)
	local rest = CFrame.new(plan.lx, 0.42, plan.lz) * CFrame.Angles(0, plan.look, 0) * CFrame.Angles(math.rad(15), 0, 0) * CFrame.Angles(0, 0, lean)
	if t < FLY then
		-- out of your hands, over and over
		local k = t / FLY
		local go = 1 - (1 - k) ^ 1.7
		local hop = k < 0.62 and 1.9 * 4 * (k / 0.62) * (1 - k / 0.62) or 0.55 * 4 * ((k - 0.62) / 0.38) * (1 - (k - 0.62) / 0.38)
		local left = (1 - k) ^ 1.5
		local p = Vector3.new(plan.bx - math.sin(plan.yaw) * 2.9, 0.7, plan.bz - math.cos(plan.yaw) * 2.9):Lerp(rest.Position, go) + Vector3.new(0, hop, 0)
		cam.CFrame = CFrame.new(p) * rest.Rotation * CFrame.Angles(-7.2 * left, 1.9 * left, -5.1 * left)
	else
		local s = t - FLY
		local rock = math.exp(-s * 5) * math.cos(s * 19) * 0.09
		local feet = clip == "run" or clip == "drag"
		local j = feet and thump("run", age, d, from) * (clip == "run" and 1.5 or 0.8) or 0
		cam.CFrame = rest * CFrame.new(0, math.abs(j) * 0.10, 0) * CFrame.Angles(-j * 0.022, 0, rock + j * 0.016)
	end
	cam.FieldOfView = 70
end

return Eyes
