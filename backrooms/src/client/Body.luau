--!strict
-- Your own body.  Roblox hides it from you in first person, and showing the real one would put the camera inside your neck.
-- So what you see is a copy that moves the way everybody else sees you move (Gait): running, a fist comes up into the corner of the picture at the front of
-- every swing and is gone again, and when you look down there are your chest and your legs.  With the flashlight on, your right hand holds it.
-- Only you see it, it touches nothing, and when he has you it makes way for the one in Limp.  No shadow: it would be one without a head.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Place = require(Shared:WaitForChild("Place"))
local Gait = require(Shared:WaitForChild("Gait"))
local Limp = require(script.Parent:WaitForChild("Limp"))

type Bit = { part: BasePart, on: string, off: boolean, rel: CFrame } -- on: which part of the body it is, or is worn on, and rel: where on it.  off: never shown
type You = { copy: Model, of: Model, bits: { Bit }, parts: { BasePart }, at: { CFrame }, count: number, new: boolean, root: BasePart }
local Body = { you = nil :: You?, look = 0, room = 1 }
local EYE = 4.55 -- how high the camera is held (Main)
local SHORT = 0.5 -- studs off the top of your chest, or it would fill the picture as soon as you look down
local rad = math.rad
local again = 0
local LIMBS: { [string]: boolean } = { Torso = true, Head = true, ["Left Arm"] = true, ["Right Arm"] = true, ["Left Leg"] = true, ["Right Leg"] = true } -- what Gait moves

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
	local you: You = { copy = copy, of = character, bits = {}, parts = {}, at = {}, count = size(character), new = true, root = root }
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
		local limb = on and on.Parent == character and on:IsA("BasePart") and LIMBS[on.Name] and on or chest
		if of == chest then d.Size -= Vector3.new(0, SHORT, 0) end
		table.insert(you.bits, { part = d, on = limb.Name, off = off, rel = limb.CFrame:Inverse() * of.CFrame })
		table.insert(you.parts, d)
	end
	copy.Name = "You"
	copy.Parent = workspace
	return you
end

-- once a frame, after the game's own camera has moved and before your hands shake it.  g: how you walk.  light: where your right arm is while it holds the
-- flashlight, and how far it is up (Torch).  sunk: how far your eyes have come down because you are on your knees.  Says where your right arm is now
function Body.step(now: number, dt: number, cam: Camera, character: Model?, g: Gait.State, light: CFrame?, up: number, sunk: number): CFrame?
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
	if not you or not you.root.Parent then return nil end
	local root = you.root
	local eye = cam.CFrame.Position
	local pitch, yaw = cam.CFrame:ToOrientation()
	local down = -math.deg(pitch)
	local quick = you.new and 1 or 1 - math.exp(-dt * 8)
	you.new = false
	Body.look += (ss((down - 4) / 26) - Body.look) * quick
	-- with your nose against a wall your arms stay at your sides
	Body.room += (ss((Place.reach(eye.X, eye.Z, -math.sin(yaw), -math.cos(yaw), 4) - 1.1) / 1.6) - Body.room) * quick

	local pose = Gait.pose(g)
	local under = CFrame.new(eye.X, root.Position.Y - sunk, eye.Z) * CFrame.Angles(0, yaw, 0)
	-- your eyes are in your head, so the arms hang from where the head has gone
	local gone = pose.Head.Position - Vector3.new(0, 1.5, 0)
	local arms: { [string]: CFrame } = {}
	for side = -1, 1, 2 do
		local name = side == 1 and "Right Arm" or "Left Arm"
		local a = CFrame.new(-gone.X, -gone.Y, -gone.Z) * pose[name]
		-- looking down you lift your hands a little, or you would never see them at your sides
		local shoulder = CFrame.new((a * CFrame.new(0, 0.5, 0)).Position)
		a = shoulder * CFrame.Angles(rad(8 + 10 * (1 - g.run)) * Body.look, rad(-9 * side) * Body.look, 0) * shoulder:Inverse() * a
		a = CFrame.new(1.5 * side, 0, 0.1):Lerp(a, 0.15 + 0.85 * Body.room)
		arms[name] = under * a
	end
	if light and up > 0 then arms["Right Arm"] = arms["Right Arm"]:Lerp(light, ss(up)) end

	-- A block of a chest right under the camera is either out of the picture or all of it.  So it goes back and forth under you: its front edge stays low in the
	-- picture from a normal look down (30 degrees) to your feet, and the further down you look, the further your legs come out from under it
	local edge = math.clamp((EYE - 4 + SHORT) / math.tan(rad(math.clamp(down + 24, 40, 100))), -0.15, 0.72)
	edge = -0.1 + (edge + 0.1) * Body.room
	-- (bent over on your knees, your chest is as far under your eyes as it always is)
	local up_ = pose.Torso.Y * (1 - g.low)
	local base = under * CFrame.new(0, 1 - SHORT, 0.5 - edge) * CFrame.Angles(rad(20 * ss((down - 28) / 30) * Body.room), 0, 0) * CFrame.new(0, SHORT - 1, 0)
	local _, twist = pose.Torso:ToOrientation()
	-- (your knees come up in front of you then; a little lower and further back than they are, or there would be nothing else in the picture)
	local legs = g.low > 0 and base * CFrame.new(0, sunk - 0.4 * g.low, 0.12 * g.low) or base
	local chest = base * CFrame.new(0, up_ - SHORT / 2, 0) * CFrame.Angles(0, twist * 0.6, 0)
	for i, b in you.bits do
		you.at[i] = (arms[b.on] or b.on == "Torso" and chest or legs * pose[b.on]) * b.rel
	end
	workspace:BulkMoveTo(you.parts, you.at, Enum.BulkMoveMode.FireCFrameChanged)
	return arms["Right Arm"]
end

return Body
