-- Procedural R6 animation (walk / sprint / crouch / idle / holding the camera up / scared), used for player
-- characters and for the bots' look-alike rigs (BotLook builds the same R6 joints, without a Humanoid).
-- Joints are Motor6Ds posed through C0 (rest C0 * pose), so nothing else fights them.
--   R = Poser.attach(char)                -- a player character (reads the Humanoid and root velocity)
--   R = Poser.attachRig(model, root)      -- a bot rig (the caller passes what it's doing)
--   foot, gait = Poser.step(R, dt, input?) -- input: speed, crouch, aim, scared, headYaw, air (all optional)

local Poser = {}

local JOINTS = {
	RootJoint = "HumanoidRootPart", Neck = "Torso",
	["Right Shoulder"] = "Torso", ["Left Shoulder"] = "Torso", ["Right Hip"] = "Torso", ["Left Hip"] = "Torso",
}

export type Rig = {
	char: Model, hum: Humanoid?, root: BasePart,
	joints: { [string]: Motor6D }, c0: { [Motor6D]: CFrame }, last: { [Motor6D]: CFrame },
	phase: number, speed: number, crouch: number, sprint: number, air: number, aim: number, scared: number,
	head: number, t: number, lastStep: number, frames: number,
}

local function new(char: Model, hum: Humanoid?, root: BasePart): Rig
	return {
		char = char, hum = hum, root = root, joints = {}, c0 = {}, last = {},
		phase = 0, speed = 0, crouch = 0, sprint = 0, air = 0, aim = 0, scared = 0, head = 0,
		t = math.random() * 10, lastStep = 0, frames = 0,
	}
end

function Poser.attach(char: Model): Rig?
	local hum = char:FindFirstChildOfClass("Humanoid")
	local root = char:FindFirstChild("HumanoidRootPart")
	if not hum or not root or not root:IsA("BasePart") then
		return nil
	end
	return new(char, hum, root)
end

function Poser.attachRig(model: Model, root: BasePart): Rig
	return new(model, nil, root)
end

local function joint(R: Rig, name: string): Motor6D?
	local m = R.joints[name]
	if m and m.Parent and m:IsDescendantOf(R.char) then
		return m
	end
	local p = R.char:FindFirstChild(JOINTS[name])
	local found = p and p:FindFirstChild(name)
	if found and found:IsA("Motor6D") then
		R.joints[name] = found
		R.c0[found] = found.C0
		R.last[found] = nil
		return found
	end
	R.joints[name] = nil
	return nil
end

local function pose(R: Rig, name: string, cf: CFrame)
	local m = joint(R, name)
	if not m then
		return
	end
	local last = R.last[m]
	if last and m.C0 ~= last then
		R.c0[m] = m.C0 -- something else changed the rest pose (avatar scaling): adopt it
	end
	local base = R.c0[m]
	if base then
		local new = base * cf
		m.C0 = new
		R.last[m] = new
	end
end

local function approach(cur: number, target: number, rate: number, dt: number): number
	return cur + (target - cur) * math.min(1, dt * rate)
end

type Input = { speed: number?, crouch: boolean?, aim: boolean?, scared: boolean?, headYaw: number?, air: boolean? }

-- Advances the animation. Returns the foot part and gait ("walk"/"run"/"crouch") when a foot lands this frame.
function Poser.step(R: Rig, dt: number, input: Input?): (BasePart?, string?)
	R.frames += 1
	local i = input or {}
	local speed, airborne, crouching, aiming, scared
	if R.hum then
		local hum = R.hum :: Humanoid
		local v = R.root.AssemblyLinearVelocity
		speed = Vector3.new(v.X, 0, v.Z).Magnitude
		local state = hum:GetState()
		airborne = state == Enum.HumanoidStateType.Freefall or state == Enum.HumanoidStateType.Jumping
		crouching = R.char:GetAttribute("Crouching") == true
		aiming = R.char:GetAttribute("Aiming") == true
		scared = false
		if hum.Health <= 0 then
			speed = 0
		end
	else
		speed = i.speed or 0
		airborne = i.air == true
		crouching = i.crouch == true
		aiming = i.aim == true
		scared = i.scared == true
	end
	R.t += dt
	R.speed = approach(R.speed, speed, 10, dt)
	R.crouch = approach(R.crouch, if crouching then 1 else 0, 8, dt)
	R.sprint = approach(R.sprint, math.clamp((speed - 15) / 5, 0, 1), 6, dt)
	R.air = approach(R.air, if airborne then 1 else 0, 10, dt)
	R.aim = approach(R.aim, if aiming then 1 else 0, 9, dt)
	R.scared = approach(R.scared, if scared then 1 else 0, 5, dt)
	R.head = approach(R.head, math.clamp(i.headYaw or 0, -1.1, 1.1), 6, dt)

	local cycle = 9 + R.sprint * 4 - R.crouch * 3.5 -- studs per two steps
	local moving = math.clamp(R.speed / 4, 0, 1) * (1 - R.air)
	local before = R.phase
	R.phase += 2 * math.pi * R.speed / cycle * dt * (1 - R.air)
	if moving < 0.05 then
		R.phase = approach(R.phase, math.round(R.phase / math.pi) * math.pi, 4, dt)
	end
	local s = math.sin(R.phase)

	-- a heel lands when the phase crosses pi/2 + k*pi
	local landedFoot: BasePart? = nil
	local gait: string? = nil
	local function k(ph: number): number
		return math.floor((ph - math.pi / 2) / math.pi)
	end
	if moving > 0.3 and k(R.phase) ~= k(before) and os.clock() - R.lastStep > 0.12 then
		R.lastStep = os.clock()
		local left = k(R.phase) % 2 == 0
		local f = R.char:FindFirstChild(if left then "Left Leg" else "Right Leg")
		landedFoot = if f and f:IsA("BasePart") then f else R.root
		gait = if R.crouch > 0.5 then "crouch" elseif R.sprint > 0.5 then "run" else "walk"
	end

	-- R6 conventions (checked on a standard rig): right-side joints swing forward with +Z, left-side with -Z;
	-- RootJoint/Neck: +X leans forward, +Z turns the head.
	local m = moving
	local legAmp = (0.55 + R.sprint * 0.4) * m * (1 - 0.5 * R.crouch)
	local armAmp = (0.5 + R.sprint * 0.6) * m * (1 - 0.6 * R.crouch) * (1 - R.aim) * (1 - 0.7 * R.scared)
	local lean = 0.06 * m + 0.25 * R.sprint + 0.35 * R.crouch - 0.1 * R.scared
	local drop = 0.85 * R.crouch
	local bob = -math.abs(s) * (0.1 + 0.1 * R.sprint) * m
	local crouchLegs = 0.95 * R.crouch
	local legL = legAmp * s + lean + crouchLegs + 0.3 * R.air
	local legR = -legAmp * s + lean + crouchLegs - 0.2 * R.air
	local breathe = math.sin(R.t * (1.6 + 2.5 * R.scared)) * (0.04 + 0.03 * R.scared) * (1 - m)
	-- holding the camera up to the eye: both arms forward, hands together
	local aimUp = 1.45 * R.aim
	local scaredUp = 1.0 * R.scared
	local armL = -armAmp * s + 0.45 * R.crouch + 0.15 * R.sprint + 1.1 * R.air + breathe + aimUp + scaredUp
	local armR = armAmp * s + 0.45 * R.crouch + 0.15 * R.sprint + 1.1 * R.air + breathe + aimUp + scaredUp
	local inward = 0.35 * R.aim + 0.25 * R.scared
	pose(R, "RootJoint", CFrame.new(0, 0, -drop + bob) * CFrame.Angles(lean, 0, 0))
	pose(R, "Neck", CFrame.Angles(-lean * 0.7 + 0.08 * R.aim, 0, R.head))
	pose(R, "Left Hip", CFrame.Angles(0, 0, -legL))
	pose(R, "Right Hip", CFrame.Angles(0, 0, legR))
	-- Angles(0, y, z): swing first, then turn about the vertical (brings the hands together in front)
	pose(R, "Left Shoulder", CFrame.Angles(0, -inward, -armL))
	pose(R, "Right Shoulder", CFrame.Angles(0, inward, armR))
	return landedFoot, gait
end

function Poser.status(R: Rig): string
	local n = 0
	for name in JOINTS do
		if joint(R, name) then
			n += 1
		end
	end
	return ("joints=%d frames=%d speed=%.1f crouch=%.2f aim=%.2f"):format(n, R.frames, R.speed, R.crouch, R.aim)
end

return Poser
