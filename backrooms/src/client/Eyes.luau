--!strict
-- You are holding the camera.  It breathes with your hands, jumps when his feet land close by, and when he gets you it shows all of it.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Beat = require(Shared:WaitForChild("Beat"))
local Pace = require(Shared:WaitForChild("Pace"))
local Kill = require(Shared:WaitForChild("Kill"))
local Gait = require(Shared:WaitForChild("Gait"))

local Eyes = {}
local M = 3
local clean: CFrame? = nil
Eyes.fov = 66
local wide = Eyes.fov -- without the zoom
Eyes.sway, Eyes.turn = 1, 1 -- how much the camera moves with your steps, and how fast you look around (Options)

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

-- and with somebody else's: how hard, and it dies away by itself
local kick, kicked = 0, 0
function Eyes.kick(hard: number) kick, kicked = math.max(kick * math.exp(-kicked / 0.075), hard), 0 end

-- zoomed in you turn slower, and how fast you look around is up to you.  The game's own camera doesn't know that, so what it turned too far since the last frame is taken back, or what is missing added
local function slower(now: CFrame, was: CFrame, big: number): CFrame
	local p, y = now:ToOrientation()
	local p0, y0 = was:ToOrientation()
	local turn = (y - y0 + math.pi) % (2 * math.pi) - math.pi
	return CFrame.new(now.Position) * CFrame.fromOrientation(math.clamp(p0 + (p - p0) / big, -1.38, 1.38), y0 + turn / big, 0)
end

-- big: how far you are zoomed in (Zoom).  g: how you walk (Gait).  The camera goes down with your weight and over to the foot you stand on, so it always fits your feet.  out: how far you lean round a corner, in studs
-- watch: something else may turn it a little first (Telly)
function Eyes.after(cam: Camera, dt: number, now: number, speed: number, g: Gait.State, mode: string, age: number, hx: number, hz: number, from: number?, out: number, big: number, watch: ((CFrame) -> CFrame)?)
	local less = (big > 1.02 and big or 1) / Eyes.turn
	if clean and math.abs(less - 1) > 0.001 then cam.CFrame = slower(cam.CFrame, clean, less) end
	if watch then cam.CFrame = watch(cam.CFrame) end
	clean = cam.CFrame
	local p = cam.CFrame.Position
	local d = math.sqrt((hx - p.X) ^ 2 + (hz - p.Z) ^ 2)
	local k = Eyes.sway
	kicked += dt
	local j = (thump(mode, age, d, from) + (kicked < 0.6 and kick * math.exp(-kicked / 0.075) * math.sin(2 * math.pi * 9 * kicked) or 0)) * k
	local much, turn = (g.run + 0.42 * g.walk) * k, 2 * math.pi * g.phase
	local up, side = -math.cos(2 * turn - 1.26) * 0.1 * much, math.cos(turn - 0.94) * 0.07 * much
	-- out of breath your shoulders go up and down
	local puff = math.sin(g.clock * 3.1) * g.tired * (1 - 0.6 * g.run) * k
	local flat = math.clamp(out / 2.1, -1, 1)
	cam.CFrame = (cam.CFrame.Rotation * CFrame.Angles(0, 0, -flat * 0.19)) + p + cam.CFrame.RightVector * out - Vector3.new(0, 0.3 * flat * flat, 0)
	cam.CFrame = cam.CFrame
		* CFrame.new(side, up + puff * 0.05 - j * 0.05, 0)
		* CFrame.Angles(
			drift(now, 1) * 0.008 * k + math.sin(2 * turn - 0.9) * 0.009 * much + puff * 0.012 - j * 0.013,
			drift(now, 20) * 0.008 * k + math.cos(turn - 0.5) * 0.009 * much,
			drift(now, 40) * 0.006 * k - math.cos(turn - 0.94) * 0.011 * much + g.roll * 0.35 * k + j * 0.004
		)
	local want = Eyes.fov + (speed > Pace.loud and 5 or 0)
	wide += (want - wide) * (1 - math.exp(-dt * 6))
	cam.FieldOfView = math.deg(2 * math.atan(math.tan(math.rad(wide) / 2) / big))
end

-- THE END.  Up in front of his face, two pulls, it tears you up to the ceiling, and then his face again, as near as it goes.  You never see the rest of you (Limp hides it from you)
-- plan: Kill.  from: where your camera was.  head: where his is
function Eyes.held(cam: Camera, plan: Kill.Plan, from: CFrame, u: number, clock: number, head: Vector3)
	local at = Kill.lens(plan, u).Position
	local hit = math.exp(-u / 0.07) + 0.55 * math.exp(-((u - Kill.PULL - 0.09) / 0.07) ^ 2) + 0.75 * math.exp(-((u - Kill.AGAIN - 0.09) / 0.07) ^ 2)
	local torn = u > Kill.RIP - 0.05 and math.exp(-(u - Kill.RIP + 0.05) / 0.13) or 0
	local wild = hit + 1.5 * torn + 0.06
	local function shake(seed: number): number return math.noise(clock * 12, seed) * wild end
	-- your head goes back as it comes off, and hangs in his hand until he turns it to him
	local back = ss((u - Kill.RIP + 0.03) / 0.08) * (1 - ss((u - Kill.RIP - 0.2) / 0.5))
	local hangs = ss((u - Kill.RIP - 0.1) / 0.3) * (1 - ss((u - Kill.FACE) / 0.3))
	local to = head + Vector3.new(0, -0.06, 0)
	local roll = 0.12 * ss((u - 0.5) / 0.6) + 0.35 * math.exp(-((u - Kill.RIP - 0.1) / 0.12) ^ 2)
	local p = at + Vector3.new(shake(3), shake(13), shake(23)) * 0.22
	local view = CFrame.lookAt(p, to) * CFrame.Angles(0.85 * back + shake(33) * 0.1, 0.3 * back + 0.1 * hangs * math.sin(u * 7) + shake(43) * 0.1, roll + 0.3 * hangs + shake(53) * 0.2)
	local w = ss(u / 0.13)
	cam.CFrame = w < 1 and from:Lerp(view, w) or view
	cam.FieldOfView = 66 - 8 * ss((u - 0.6) / 0.5) + 14 * ss((u - Kill.RIP) / 0.08) * (1 - ss((u - Kill.FACE) / 0.3))
end

return Eyes
