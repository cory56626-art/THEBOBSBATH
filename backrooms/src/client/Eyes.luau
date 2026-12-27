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
function Eyes.forget() clean = nil end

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

-- face to face, exactly like the test video.  at: where he stands.  from: where your camera was when he reached you
function Eyes.held(cam: Camera, at: any, from: CFrame, u: number, now: number)
	local r = CFrame.new(at.x, 0, at.z) * CFrame.Angles(0, at.yaw, 0)
	local function spot(ahead: number, left: number, up: number): Vector3
		return (r * CFrame.new(-left * M, up * M, -ahead * M)).Position
	end
	local c = Clip.load("grab")
	local short = (c.dist[#c.dist] - Clip.travelled("grab", u)) / M
	local shake = Vector3.new(drift(now, 3), drift(now, 13), drift(now, 23)) * 0.03
	local up = ss((u - 0.10) / 0.75)
	local eye = spot(1.42 + 0.16 * ss((u + 0.25) / 0.5), 0.10, 1.52) + shake
	local aim = spot(-short, 0, 1.62):Lerp(spot(0, -0.06, 2.12), up) + shake * 1.4
	local hit = math.exp(-u / 0.09) * math.sin(2 * math.pi * 9 * u) * 0.03
	local view = CFrame.lookAt(eye, aim) * CFrame.Angles(-hit, 0, hit * 0.4)
	local w = ss(u / 0.2)
	cam.CFrame = w < 1 and from:Lerp(view, w) or view
	cam.FieldOfView += (60 - cam.FieldOfView) * math.min(1, w * 0.3)
end

-- the camera on the carpet, still filming.  u: seconds since it hit
local lie: { Vector3 }? = nil
function Eyes.fallen(cam: Camera, at: any, u: number)
	local r = CFrame.new(at.x, 0, at.z) * CFrame.Angles(0, at.yaw, 0)
	if not lie then
		local p0 = (r * CFrame.new(0, 0, -1.5 * M)).Position
		local best = p0
		for _, q in { { 1.5, -2.1 }, { 1.5, 2.1 }, { 1.7, -1.7 }, { 1.7, 1.7 }, { 1.9, -1.35 }, { 1.9, 1.35 }, { 2.4, -1.1 }, { 2.4, 1.1 }, { 1.2, -1.2 }, { 1.2, 1.2 } } do
			local p = (r * CFrame.new(-q[2] * M, 0, -q[1] * M)).Position
			if Place.clear(p0.X, p0.Z, p.X, p.Z, 0.7) then
				best = p
				break
			end
		end
		lie = { best, (r * CFrame.new(0, 1.18 * M, -0.55 * M)).Position }
	end
	local l = lie :: { Vector3 }
	local hop = math.abs(math.cos(u * 11)) * math.exp(-u * 8) * 0.5
	local roll = math.rad(82) + math.exp(-u * 6) * math.cos(u * 21) * 0.28
	cam.CFrame = CFrame.lookAt(l[1] + Vector3.new(0, 0.34 + hop, 0), l[2]) * CFrame.Angles(0, 0, roll)
	cam.FieldOfView = 66
end
function Eyes.pickUp() lie = nil end

return Eyes
