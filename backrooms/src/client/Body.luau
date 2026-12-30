--!strict
-- Your own body.  Roblox hides it from you in first person, and showing the real one would put the camera inside your neck.
-- So what you see is a copy that walks the way your avatar does.  Only the arms are ours: while you run your fists pump up into the picture, one and
-- then the other, and as soon as you look down a little your hands are there, then your chest and your legs.
-- Only you see it, it touches nothing, and when he has you it makes way for the one in Limp.  No shadow: it would be one without a head.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Place = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Place"))
local Limp = require(script.Parent:WaitForChild("Limp"))

type Bit = { part: BasePart, of: BasePart, on: string, off: boolean } -- on: which part of the body it is, or is worn on.  off: never shown
type You = { copy: Model, of: Model, bits: { Bit }, parts: { BasePart }, at: { CFrame }, count: number, new: boolean }
local Body = { you = nil :: You?, run = 0, walk = 0, look = 0, room = 1, peak = 0.6, alive = 1, stride = 0, statue = false }
local EYE = 4.55 -- how high the camera is held (Main)
local SHORT = 0.5 -- studs off the top of your chest, or it would fill the picture as soon as you look down
local RUNS = 15 -- studs a second: faster than this you are running (Pace)
local rad = math.rad
local again = 0

local function ss(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function size(character: Model): number
	local n = 0
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Clothing") or d:IsA("Decal") or d:IsA("CharacterMesh") then n += 1 end
	end
	return n
end
-- what a hat, a bag, a sleeve is fastened to: the part of your body with an attachment of the same name
local function wornOn(handle: BasePart, character: Model): Instance?
	for _, a in handle:GetChildren() do
		if a:IsA("Attachment") then
			for _, p in character:GetChildren() do
				if p:IsA("BasePart") and p:FindFirstChild(a.Name) then return p end
			end
		end
	end
	return nil
end

function Body.drop()
	local you = Body.you
	if you then you.copy:Destroy() end
	Body.you, again = nil, 0
end

local function make(character: Model): You?
	local root, head, chest = character:FindFirstChild("HumanoidRootPart") :: BasePart?, character:FindFirstChild("Head") :: BasePart?, character:FindFirstChild("Torso") :: BasePart?
	if not root or not head or not chest or not character:FindFirstChildOfClass("Humanoid") then return nil end
	-- which piece of the copy is which of yours
	local mine: { BasePart } = {}
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(mine, d)
			d:SetAttribute("Bit", #mine)
		end
	end
	local copy = Limp.copy(character)
	for _, d in mine do d:SetAttribute("Bit", nil) end
	if not copy then return nil end
	local from = root.CFrame:Inverse()
	local you: You = { copy = copy, of = character, bits = {}, parts = {}, at = {}, count = size(character), new = true }
	for _, d in copy:GetDescendants() do
		if d:IsA("Decal") and d.Parent and d.Parent.Name == "Head" then d.LocalTransparencyModifier = 1 end
		if not d:IsA("BasePart") then continue end
		local of = mine[d:GetAttribute("Bit") :: number]
		d:SetAttribute("Bit", nil)
		if not of then continue end
		d.CastShadow = false
		local on: Instance?, off = of, of == head
		if of.Parent ~= character then
			-- something you wear.  On your head, or big enough to get in front of the camera: leave it off
			on = wornOn(of, character)
			local c = from * of.CFrame
			off = on == head or not on and c.Y > 1
			for i = 0, 7 do
				local p = c * Vector3.new((i % 2 - 0.5) * of.Size.X, (i // 2 % 2 - 0.5) * of.Size.Y, (i // 4 - 0.5) * of.Size.Z)
				if p.Z < 0.4 and p.Y > 1.1 then off = true end
			end
		end
		if off then d.LocalTransparencyModifier = 1 end
		if of == chest then d.Size -= Vector3.new(0, SHORT, 0) end
		table.insert(you.bits, { part = d, of = of, on = on and on.Name or "Torso", off = off })
		table.insert(you.parts, d)
	end
	copy.Name = "You"
	copy.Parent = workspace
	return you
end

-- one arm, seen from under your eyes.  s: how far forward it swings just now, -1 to 1.  down: how far down you look, in degrees
local function arm(side: number, s: number, down: number): CFrame
	local run, walk = Body.run * Body.room, Body.walk
	-- level: running, each fist comes up into the picture and goes again.  Walking, they stay just under it
	local up = 8 * (1 - run - walk) + (30 + 20 * s) * walk + (74 + 26 * s) * run
	-- looking down: hands up a little in front of you, and back to your sides when you look at your feet
	local look = Body.look * Body.room
	up += (56 + (6 + 8 * run) * s * (run + walk) - up) * look * (1 - 0.25 * run)
	local far = 1.05 * run * (1 - ss((down - 20) / 30)) + 0.65 * look
	return CFrame.new(side * (1.5 - 0.06 * run - 0.1 * look), 0.3 + 0.1 * run, 0.3 - far)
		* CFrame.Angles(0, side * rad((9 + 5 * s) * run + 13 * look), 0)
		* CFrame.Angles(rad(up), 0, side * rad(3))
		* CFrame.new(0, -0.5, 0)
end

-- once a frame, after the game's own camera has moved and before your hands shake it.  speed: studs a second
function Body.step(now: number, dt: number, cam: Camera, character: Model?, speed: number)
	local you = Body.you
	if you and (you.of ~= character or not you.of.Parent) then
		Body.drop()
		you = nil
	end
	-- clothes and hair can come in later than you do
	if character and character.Parent and now > again then
		if you and you.count ~= size(character) then
			Body.drop()
			you = nil
		end
		again = now + 1
		if not you then
			you = make(character)
			Body.you = you
		end
	end
	local root = you and you.of:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not you or not root then return end
	local eye = cam.CFrame.Position
	local pitch, yaw = cam.CFrame:ToOrientation()
	local down = -math.deg(pitch)
	local fx, fz = -math.sin(yaw), -math.cos(yaw)
	local quick = you.new and 1 or 1 - math.exp(-dt * 8)
	you.new = false
	local running = ss((speed - RUNS + 2) / 4)
	Body.run += (running - Body.run) * quick
	Body.walk += (ss(speed / 5) * (1 - running) - Body.walk) * quick
	Body.look += (ss((down - 4) / 20) * (1 - 0.55 * ss((down - 55) / 22)) - Body.look) * quick
	-- with your nose against a wall your arms stay at your sides
	Body.room += (ss((Place.reach(eye.X, eye.Z, fx, fz, 4) - 1.1) / 1.6) - Body.room) * quick

	local from = root.CFrame:Inverse()
	-- how far each arm of your avatar swings, whatever animation it has
	local swing = { 0, 0 }
	Body.peak = math.max(0.25, Body.peak * math.exp(-dt * 0.5))
	for _, b in you.bits do
		local i = b.of.Parent == you.of and (b.on == "Left Arm" and 1 or b.on == "Right Arm" and 2) or nil
		if i then
			local v = from:VectorToWorldSpace(-b.of.CFrame.UpVector)
			swing[i] = math.atan2(-v.Z, -v.Y)
			Body.peak = math.max(Body.peak, math.min(1.2, math.abs(swing[i])))
		end
	end
	-- An avatar whose own animation doesn't play would slide along like a statue.  Then we swing it ourselves
	Body.alive = math.max(math.abs(swing[1]), math.abs(swing[2]), if speed > 3 then Body.alive * math.exp(-dt * 3) else 1)
	Body.stride += speed * dt * 0.42
	local statue = Body.alive < 0.08
	Body.statue = Body.statue or statue
	local beat = math.sin(Body.stride)
	if statue then swing[1], swing[2] = beat * Body.peak, -beat * Body.peak end
	local arms = { ["Left Arm"] = arm(-1, math.clamp(swing[1] / Body.peak, -1, 1), down), ["Right Arm"] = arm(1, math.clamp(swing[2] / Body.peak, -1, 1), down) }

	-- A block of a chest right under the camera is either out of the picture or all of it.  So it goes back and forth under you: its front edge stays low in the
	-- picture from a normal look down (30 degrees) to your feet, and the further down you look, the further your legs come out from under it
	local edge = math.clamp((EYE - 4 + SHORT) / math.tan(rad(math.clamp(down + 24, 40, 100))), -0.15, 0.72)
	edge = -0.1 + (edge + 0.1) * Body.room
	local under = CFrame.new(eye.X, root.Position.Y, eye.Z) * CFrame.Angles(0, yaw, 0)
	local base = under * CFrame.new(0, 1 - SHORT, 0.5 - edge) * CFrame.Angles(rad(20 * ss((down - 28) / 30) * Body.room), 0, 0) * CFrame.new(0, SHORT - 1, 0)
	for i, b in you.bits do
		local a = arms[b.on]
		local at = from * b.of.CFrame
		if a then
			-- worn on an arm: it goes along with it
			local limb = you.of:FindFirstChild(b.on) :: BasePart?
			at = if limb and limb ~= b.of then a * limb.CFrame:Inverse() * b.of.CFrame else a
		elseif statue and (b.of.Name == "Left Leg" or b.of.Name == "Right Leg") then
			local s = b.of.Name == "Left Leg" and -1 or 1
			at = CFrame.new(0.5 * s, -1, 0) * CFrame.Angles(0.8 * beat * s * math.min(1, speed / 12), 0, 0) * CFrame.new(0, -1, 0)
		elseif b.on == "Torso" then
			at = CFrame.new(0, -SHORT / 2, 0) * at
		end
		you.at[i] = (a and under or base) * at
	end
	workspace:BulkMoveTo(you.parts, you.at, Enum.BulkMoveMode.FireCFrameChanged)
end

return Body
