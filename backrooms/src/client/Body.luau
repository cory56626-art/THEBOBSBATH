--!strict
-- Your own body, for when you look down.  Roblox hides it from you in first person, and showing the real one would put the camera inside your neck.
-- So what you see is a copy that does whatever your avatar does, standing just behind the camera.  Look down and your hands come up into the picture.
-- Only you see it, it touches nothing, and when he has you it makes way for the one in Limp.  No shadow: it would be one without a head.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Place = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Place"))
local Limp = require(script.Parent:WaitForChild("Limp"))

type Bit = { part: BasePart, of: BasePart, arm: string?, off: boolean } -- arm: which piece of an arm it is, or is worn on.  off: never shown
type Arm = { side: string, shoulder: Attachment, elbow: Attachment, hand: BasePart }
type You = { copy: Model, of: Model, chest: BasePart, bits: { Bit }, parts: { BasePart }, at: { CFrame }, arms: { Arm }, count: number, back: number, x: number, z: number, look: number, new: boolean, gone: boolean }
local Body = { you = nil :: You? }
local EYE = 4.55 -- how high the camera is held (Main)
local GAP = 0.38 -- studs from the camera back to your chest
local LOOSE = 0.12 -- you may sway this much before the rest is moved along.  Without it your feet would slide with every breath
local HANDS, ELBOW, IN = math.rad(38), math.rad(34), math.rad(24) -- how far your arms come up when you look down, and your hands in
local again = 0

local function ss(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
local function size(character: Model): number
	local n = 0
	for _, d in character:GetDescendants() do
		if d:IsA("BasePart") or d:IsA("Clothing") or d:IsA("Decal") then n += 1 end
	end
	return n
end
-- the middle of the top of your chest, seen from the middle of you
local function neck(from: CFrame, chest: BasePart): Vector3
	return from * (chest.CFrame * Vector3.new(0, chest.Size.Y / 2, 0))
end

-- what a hat, a bag, a sleeve is fastened to: the piece of your body with an attachment of the same name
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
	local root, head, chest = character:FindFirstChild("HumanoidRootPart") :: BasePart?, character:FindFirstChild("Head") :: BasePart?, character:FindFirstChild("UpperTorso") :: BasePart?
	local human = character:FindFirstChildOfClass("Humanoid")
	if not root or not head or not chest or not human then return nil end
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
	local n = neck(from, chest)
	local back = chest.Size.Z / 2 + GAP
	local you: You = { copy = copy, of = character, chest = chest, bits = {}, parts = {}, at = {}, arms = {}, count = size(character), back = back, x = 0, z = 0, look = 0, new = true, gone = false }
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
			off = on == head or not on and c.Y > n.Y
			for i = 0, 7 do
				local p = c * Vector3.new((i % 2 - 0.5) * of.Size.X, (i // 2 % 2 - 0.5) * of.Size.Y, (i // 4 - 0.5) * of.Size.Z)
				if p.Z - n.Z + back < 0.15 and p.Y > EYE - 0.45 - human.HipHeight - root.Size.Y / 2 then off = true end
			end
		end
		if off then d.LocalTransparencyModifier = 1 end
		local arm = on and (on.Name:find("Arm") or on.Name:find("Hand")) and on.Name or nil
		table.insert(you.bits, { part = d, of = of, arm = arm, off = off })
		table.insert(you.parts, d)
	end
	for _, side in { "Left", "Right" } do
		local upper, hand = character:FindFirstChild(side .. "UpperArm"), character:FindFirstChild(side .. "Hand")
		local shoulder, elbow = chest:FindFirstChild(side .. "ShoulderRigAttachment"), upper and upper:FindFirstChild(side .. "ElbowRigAttachment")
		if shoulder and elbow and hand then table.insert(you.arms, { side = side, shoulder = shoulder :: Attachment, elbow = elbow :: Attachment, hand = hand :: BasePart }) end
	end
	copy.Name = "You"
	copy.Parent = workspace
	return you
end

-- once a frame, after the game's own camera has moved and before your hands shake it
function Body.step(now: number, dt: number, cam: Camera, character: Model?)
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
	local from = root.CFrame:Inverse()
	-- your chest stays behind the camera.  When you lean into a run your legs trail behind
	local n = neck(from, you.chest)
	local bx, bz = math.sin(yaw), math.cos(yaw)
	local room = Place.reach(eye.X, eye.Z, bx, bz, 3) - you.back + GAP - 0.05 -- with your back to a wall there is less
	local stand = math.max(0, math.min(you.back, room))
	local x, z = -n.X, stand - n.Z
	-- very tall, and no room at all: the camera would be inside your chest
	local gone = stand < you.back - GAP + 0.05 and root.Position.Y + n.Y > eye.Y - 0.35
	if gone ~= you.gone then
		you.gone = gone
		for _, b in you.bits do if not b.off then b.part.LocalTransparencyModifier = gone and 1 or 0 end end
	end
	local off = math.sqrt((x - you.x) ^ 2 + (z - you.z) ^ 2)
	if you.new or off > 3 then
		you.x, you.z = x, z
	elseif off > LOOSE then
		local k = (off - LOOSE) / off * (1 - math.exp(-dt * 14))
		you.x += (x - you.x) * k
		you.z += (z - you.z) * k
	end
	-- looking down: arms up a little, as far as there is room in front of you
	local up = ss((-math.deg(pitch) - 22) / 26) * ss((Place.reach(eye.X, eye.Z, -bx, -bz, 3) - 0.5) / 1.1)
	you.look = you.new and up or you.look + (up - you.look) * (1 - math.exp(-dt * 9))
	you.new = false
	local turn: { [string]: CFrame } = {}
	if you.look > 0.001 then
		for _, a in you.arms do
			local s, e, h = from * a.shoulder.WorldPosition, from * a.elbow.WorldPosition, from * a.hand.Position
			-- how far up it is already.  They go on swinging, only less
			local now_ = math.atan2(s.Z - h.Z, s.Y - h.Y)
			local lift = CFrame.new(s) * CFrame.Angles((HANDS - 0.55 * math.clamp(now_, -1.6, 1.6)) * you.look, 0, 0) * CFrame.new(-s)
			local bend = lift * CFrame.new(e) * CFrame.Angles(0, (a.side == "Left" and -IN or IN) * you.look, 0) * CFrame.Angles(ELBOW * you.look, 0, 0) * CFrame.new(-e)
			turn[a.side .. "UpperArm"], turn[a.side .. "LowerArm"], turn[a.side .. "Hand"] = lift, bend, bend
		end
	end
	local base = CFrame.new(eye.X, root.Position.Y, eye.Z) * CFrame.Angles(0, yaw, 0) * CFrame.new(you.x, 0, you.z)
	for i, b in you.bits do
		local t = b.arm and turn[b.arm]
		you.at[i] = if t then base * t * from * b.of.CFrame else base * from * b.of.CFrame
	end
	workspace:BulkMoveTo(you.parts, you.at, Enum.BulkMoveMode.FireCFrameChanged)
end

return Body
