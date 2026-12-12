--!strict
-- Weapon moves for player characters, made in code: an overhead hammer blow, a side swing, jabs, gun recoil, an
-- overarm throw. Each is a short curve of joint rotations laid on top of whatever Roblox's own animation is doing
-- that frame (it runs just after animation, just before physics), so walking and swinging mix.
--   Arms.play(character, "side")    -- "overhead" | "side" | "jab" | "recoil" | "bigrecoil" | "throw" | "push" | "heal"
local RunService = game:GetService("RunService")

local Arms = {}

local A = CFrame.Angles
local active: { [Model]: { move: string, t0: number, dur: number, side: string } } = {}
-- what we wrote to each joint last frame, so a joint nothing else animates doesn't keep piling our rotation up.
-- A joint is a Motor6D (classic rigs) or an AnimationConstraint (Roblox's newer avatars); both have Transform.
local written: { [any]: { set: CFrame, base: CFrame } } = {}

local DUR = { overhead = 0.55, side = 0.4, jab = 0.24, recoil = 0.16, bigrecoil = 0.45, throw = 0.5, push = 0.42, heal = 0.7 }

local jabSide: { [Model]: string } = {}

function Arms.play(char: Model?, move: string)
	if not char or not DUR[move] then
		return
	end
	local side = "Right"
	if move == "jab" then
		side = if jabSide[char] == "Right" then "Left" else "Right"
		jabSide[char] = side
	end
	active[char] = { move = move, t0 = os.clock(), dur = DUR[move], side = side }
end

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function lerp(a: number, b: number, x: number): number
	return a + (b - a) * x
end
local function bump(x: number): number
	return math.sin(math.pi * math.clamp(x, 0, 1))
end

-- piecewise curve through (t, value) keys
local function curve(keys: { { number } }, t: number): number
	if t <= keys[1][1] then
		return keys[1][2]
	end
	for i = 2, #keys do
		local k0, k1 = keys[i - 1], keys[i]
		if t <= k1[1] then
			return lerp(k0[2], k1[2], ease((t - k0[1]) / (k1[1] - k0[1])))
		end
	end
	return keys[#keys][2]
end

-- this frame's extra rotation per joint, for a move at time t (0..1)
local function pose(move: string, t: number, side: string): { [string]: CFrame }
	local s = if side == "Left" then -1 else 1
	if move == "overhead" then
		local a = curve({ { 0, 0 }, { 0.32, 2.7 }, { 0.5, 0.25 }, { 1, 0 } }, t)
		local w = curve({ { 0, 0 }, { 0.32, 0.25 }, { 0.5, -0.35 }, { 1, 0 } }, t)
		return { RightShoulder = A(a, 0, 0), LeftShoulder = A(a * 0.85, 0, 0), Waist = A(w, 0, 0) }
	elseif move == "side" then
		local y = curve({ { 0, 0 }, { 0.3, -1.3 }, { 0.55, 1.2 }, { 1, 0 } }, t)
		local lift = bump(t) * 0.9
		local w = curve({ { 0, 0 }, { 0.3, 0.45 }, { 0.55, -0.55 }, { 1, 0 } }, t)
		return { RightShoulder = A(0, y, 0) * A(lift, 0, 0), Waist = A(0, w, 0) }
	elseif move == "jab" then
		local b = bump(t)
		return { [side .. "Shoulder"] = A(1.35 * b, 0, -0.15 * s * b), [side .. "Elbow"] = A(-0.7 * b, 0, 0), Waist = A(0, 0.25 * s * b, 0) }
	elseif move == "recoil" then
		local k = (1 - t) ^ 2
		return { RightShoulder = A(0.3 * k, 0, 0), RightElbow = A(0.25 * k, 0, 0) }
	elseif move == "bigrecoil" then
		local k = (1 - t) ^ 2
		return { RightShoulder = A(0.55 * k, 0, 0), LeftShoulder = A(0.4 * k, 0, 0), Waist = A(0.2 * k, 0, 0) }
	elseif move == "throw" then
		local a = curve({ { 0, 0 }, { 0.38, 3.3 }, { 0.58, 1.0 }, { 1, 0 } }, t)
		local w = curve({ { 0, 0 }, { 0.38, 0.3 }, { 0.58, -0.3 }, { 1, 0 } }, t)
		return { RightShoulder = A(a, 0, 0), Waist = A(w, 0, 0), LeftShoulder = A(0.8 * bump(t), 0, 0) }
	elseif move == "push" then
		local b = bump(t)
		return { RightShoulder = A(1.4 * b, 0, 0), LeftShoulder = A(1.4 * b, 0, 0), RightElbow = A(-0.6 * b, 0, 0), LeftElbow = A(-0.6 * b, 0, 0) }
	elseif move == "heal" then
		local b = bump(t)
		return { RightShoulder = A(1.1 * b, 0, 0.2 * b), LeftShoulder = A(1.1 * b, 0, -0.2 * b), Waist = A(0.3 * b, 0, 0) }
	end
	return {}
end

local JOINT_PART = {
	RightShoulder = "RightUpperArm",
	LeftShoulder = "LeftUpperArm",
	RightElbow = "RightLowerArm",
	LeftElbow = "LeftLowerArm",
	Waist = "UpperTorso",
}

RunService.PreSimulation:Connect(function()
	local now = os.clock()
	for char, a in active do
		local t = (now - a.t0) / a.dur
		if t >= 1 or not char.Parent then
			active[char] = nil
		end
		local p = pose(a.move, math.min(t, 1), a.side)
		for joint, rot in p do
			local part = char:FindFirstChild(JOINT_PART[joint])
			local m = part and part:FindFirstChild(joint)
			if m and (m:IsA("Motor6D") or m:IsA("AnimationConstraint")) then
				local mo = m :: any
				local w = written[mo]
				local base = mo.Transform
				if w and base == w.set then
					base = w.base -- nothing else animated it since our last write
				end
				local set = base * rot
				mo.Transform = set
				written[mo] = { set = set, base = base }
			end
		end
	end
	for m, w in written do
		if not m.Parent then
			written[m] = nil
		elseif m.Transform == w.set then
			-- a finished move: give the joint back exactly what it had
			local still = false
			local part = m.Parent
			local char = part and part.Parent
			if char and active[char :: Model] then
				still = true
			end
			if not still then
				m.Transform = w.base
				written[m] = nil
			end
		else
			written[m] = nil
		end
	end
end)

return Arms
