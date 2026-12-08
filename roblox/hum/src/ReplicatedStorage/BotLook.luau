-- What a bot looks like: a classic R6 avatar built from parts on each client (same seed -> same look everywhere).
-- Body colours, a shirt and pants, short or long sleeves, hair or a hat, maybe headphones or a backpack, the
-- classic face, and an overhead name tag drawn exactly like the one players get (see NameTag).
-- No Humanoid: Bots.client moves the anchored HumanoidRootPart and Poser swings the R6 Motor6Ds.

local Rng = require(script.Parent:WaitForChild("Rng"))
local NameTag = require(script.Parent:WaitForChild("NameTag"))

local BotLook = {}

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

local SKIN = { rgb(245, 205, 48), rgb(234, 184, 146), rgb(204, 142, 105), rgb(160, 95, 53), rgb(124, 92, 70),
	rgb(255, 204, 153), rgb(215, 197, 154), rgb(253, 234, 141), rgb(86, 66, 54) }
local SHIRT = { rgb(13, 105, 172), rgb(196, 40, 28), rgb(40, 127, 71), rgb(27, 42, 53), rgb(242, 243, 243),
	rgb(107, 50, 124), rgb(218, 133, 65), rgb(99, 95, 98), rgb(255, 102, 204), rgb(17, 17, 17), rgb(91, 154, 76),
	rgb(4, 175, 236), rgb(255, 176, 0), rgb(117, 0, 0) }
local PANTS = { rgb(39, 70, 45), rgb(27, 42, 53), rgb(52, 58, 84), rgb(17, 17, 17), rgb(124, 92, 70), rgb(99, 95, 98),
	rgb(163, 162, 165), rgb(13, 105, 172), rgb(110, 153, 202) }
local HAIR = { rgb(17, 17, 17), rgb(86, 66, 54), rgb(124, 92, 70), rgb(215, 197, 154), rgb(226, 155, 64),
	rgb(255, 102, 204), rgb(4, 175, 236), rgb(196, 40, 28), rgb(248, 248, 248) }

local function p(model: Model, name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local x = Instance.new("Part")
	x.Name = name
	x.Size = size
	x.Color = color
	x.Material = material or Enum.Material.SmoothPlastic
	x.TopSurface = Enum.SurfaceType.Smooth
	x.BottomSurface = Enum.SurfaceType.Smooth
	x.CanCollide = false
	x.CanQuery = false
	x.CanTouch = false
	x.Massless = true
	x.CastShadow = true
	x.Parent = model
	return x
end

local function motor(name: string, p0: BasePart, p1: BasePart, c0: CFrame, c1: CFrame)
	local m = Instance.new("Motor6D")
	m.Name = name
	m.Part0 = p0
	m.Part1 = p1
	m.C0 = c0
	m.C1 = c1
	m.Parent = p0
end

-- weld an accessory part to the head at an offset (head space)
local function wear(head: BasePart, part: BasePart, offset: CFrame)
	part.CFrame = head.CFrame * offset
	local w = Instance.new("Weld")
	w.Part0 = head
	w.Part1 = part
	w.C0 = offset
	w.Parent = part
end

function BotLook.build(seed: number, name: string): Model
	local r = Rng.new(seed)
	local model = Instance.new("Model")
	model.Name = name
	local skin = r:pick(SKIN)
	local shirt = r:pick(SHIRT)
	local pants = r:pick(PANTS)
	local sleeves = r:chance(0.5)
	local noob = r:chance(0.06)
	if noob then
		skin, shirt, pants, sleeves = rgb(245, 205, 48), rgb(13, 105, 172), rgb(39, 70, 45), false
	end

	local root = p(model, "HumanoidRootPart", Vector3.new(2, 2, 1), skin)
	root.Transparency = 1
	root.Anchored = true
	root.Massless = false
	local torso = p(model, "Torso", Vector3.new(2, 2, 1), shirt)
	local head = p(model, "Head", Vector3.new(2, 1, 1), skin)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Head
	mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
	mesh.Parent = head
	local face = Instance.new("Decal")
	face.Name = "face"
	face.Texture = "rbxasset://textures/face.png"
	face.Face = Enum.NormalId.Front
	face.Parent = head
	local armColor = if sleeves then shirt else skin
	local la = p(model, "Left Arm", Vector3.new(1, 2, 1), armColor)
	local ra = p(model, "Right Arm", Vector3.new(1, 2, 1), armColor)
	local ll = p(model, "Left Leg", Vector3.new(1, 2, 1), pants)
	local rl = p(model, "Right Leg", Vector3.new(1, 2, 1), pants)
	model.PrimaryPart = root

	-- the standard R6 joints (so Poser's conventions hold)
	motor("RootJoint", root, torso, CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
		CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0))
	motor("Neck", torso, head, CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
		CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0))
	motor("Right Shoulder", torso, ra, CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
		CFrame.new(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0))
	motor("Left Shoulder", torso, la, CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
		CFrame.new(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0))
	motor("Right Hip", torso, rl, CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
		CFrame.new(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0))
	motor("Left Hip", torso, ll, CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
		CFrame.new(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0))
	root.CFrame = CFrame.new(0, 3, 0)
	torso.CFrame = root.CFrame
	head.CFrame = torso.CFrame * CFrame.new(0, 1.5, 0)

	-- shirt details: a stripe, a logo square or a hoodie pocket
	local detail = r:int(1, 5)
	if detail == 1 then
		local s = p(model, "Stripe", Vector3.new(2.02, 0.4, 1.02), r:pick(SHIRT))
		wear(torso, s, CFrame.new(0, 0.2, 0))
	elseif detail == 2 then
		local s = p(model, "Logo", Vector3.new(0.7, 0.7, 0.05), r:pick(SHIRT))
		wear(torso, s, CFrame.new(0, 0.3, -0.52))
	elseif detail == 3 then
		local s = p(model, "Pocket", Vector3.new(1.3, 0.5, 0.06), shirt:Lerp(Color3.new(0, 0, 0), 0.2))
		wear(torso, s, CFrame.new(0, -0.55, -0.52))
	end

	-- hair or a hat
	local hairColor = r:pick(HAIR)
	local top = if noob then 0 else r:int(1, 7)
	if top == 1 or top == 2 then -- short hair
		local h = p(model, "Hair", Vector3.new(1.3, 0.35, 1.3), hairColor)
		wear(head, h, CFrame.new(0, 0.62, 0.05))
		local back = p(model, "HairBack", Vector3.new(1.3, 0.7, 0.3), hairColor)
		wear(head, back, CFrame.new(0, 0.35, 0.55))
	elseif top == 3 then -- long hair
		local h = p(model, "Hair", Vector3.new(1.35, 0.4, 1.35), hairColor)
		wear(head, h, CFrame.new(0, 0.62, 0.05))
		local back = p(model, "HairBack", Vector3.new(1.4, 1.5, 0.35), hairColor)
		wear(head, back, CFrame.new(0, -0.05, 0.6))
	elseif top == 4 then -- cap
		local c = p(model, "Cap", Vector3.new(1.32, 0.45, 1.32), r:pick(SHIRT))
		wear(head, c, CFrame.new(0, 0.65, 0))
		local brim = p(model, "Brim", Vector3.new(1.2, 0.1, 0.7), c.Color)
		local backwards = r:chance(0.4)
		wear(head, brim, if backwards then CFrame.new(0, 0.48, 0.85) * CFrame.Angles(math.rad(8), math.pi, 0)
			else CFrame.new(0, 0.48, -0.85) * CFrame.Angles(math.rad(-8), 0, 0))
	elseif top == 5 then -- beanie
		local b = p(model, "Beanie", Vector3.new(1.35, 0.7, 1.35), r:pick(SHIRT))
		local m2 = Instance.new("SpecialMesh")
		m2.MeshType = Enum.MeshType.Sphere
		m2.Parent = b
		wear(head, b, CFrame.new(0, 0.55, 0.02))
	elseif top == 6 then -- spiky
		for k = -1, 1 do
			local w = Instance.new("WedgePart")
			w.Name = "Spike"
			w.Size = Vector3.new(0.4, 0.6, 1.1)
			w.Color = hairColor
			w.CanCollide, w.CanQuery, w.CanTouch, w.Massless = false, false, false, true
			w.Parent = model
			wear(head, w, CFrame.new(k * 0.42, 0.8, 0.1))
		end
	end
	if not noob and r:chance(0.18) then
		local band = p(model, "Headphones", Vector3.new(1.5, 0.15, 0.25), rgb(30, 30, 30))
		wear(head, band, CFrame.new(0, 0.75, 0))
		for _, sx in { -0.72, 0.72 } do
			local cup = p(model, "Cup", Vector3.new(0.25, 0.6, 0.6), r:pick(SHIRT))
			wear(head, cup, CFrame.new(sx, 0.1, 0))
		end
	end
	if r:chance(0.25) then
		local pack = p(model, "Backpack", Vector3.new(1.4, 1.5, 0.6), r:pick(SHIRT):Lerp(Color3.new(0, 0, 0), 0.3))
		wear(torso, pack, CFrame.new(0, 0.1, 0.8))
	end
	-- everyone carries the camera on a strap
	local cam = p(model, "CameraBody", Vector3.new(0.7, 0.45, 0.3), rgb(28, 28, 30))
	wear(torso, cam, CFrame.new(0.35, -0.35, -0.65))

	-- a flashlight that comes on in the dark
	local light = Instance.new("SpotLight")
	light.Name = "Flashlight"
	light.Face = Enum.NormalId.Front
	light.Angle = 45
	light.Range = 45
	light.Brightness = 2.2
	light.Color = rgb(255, 244, 220)
	light.Shadows = false
	light.Enabled = false
	light.Parent = head

	NameTag.attach(model, head, name)
	return model
end

return BotLook
