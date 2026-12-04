-- LarryProps: physical things the client builds and animates.
--   Props.item(name)          -> Model: a pantry item / dish you can hold (kibble bag, tuna can, fish, plate of food...)
--   Props.staff(name)         -> rig for a helper (Grandma Ruth, Mop-Bot 3000, Sir Barnaby)
--   Props.poseStaff(rig, root, state) -> moves the rig (walk cycle, pouring, petting, sweeping, knitting...)
--   Props.balloon(color), Props.urn(), Props.partyHat()

local Data = require(script.Parent:WaitForChild("LarryData"))

local Props = {}

local function part(props: { [string]: any }): BasePart
	local p: BasePart = if props.Wedge then Instance.new("WedgePart") else Instance.new("Part")
	props.Wedge = nil
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	local mesh = props.Mesh
	props.Mesh = nil
	for k, v in props do
		(p :: any)[k] = v
	end
	if mesh then
		local m = Instance.new("SpecialMesh")
		m.MeshType = mesh
		m.Parent = p
	end
	return p
end

local function labelOn(p: BasePart, text: string, face: Enum.NormalId?)
	local g = Instance.new("SurfaceGui")
	g.Face = face or Enum.NormalId.Front
	g.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	g.PixelsPerStud = 60
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(1, 1)
	l.Text = text
	l.TextScaled = true
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0.4
	l.Parent = g
	g.Parent = p
end

-- an item as a little model; PrimaryPart sits at its base
function Props.item(name: string): Model
	local m = Instance.new("Model")
	m.Name = name
	local item = Data.ITEMS[name]
	local look = Data.LOOKS[name]
	local main: BasePart
	if item and item.kind == "dish" then
		main = part({ Name = "Plate", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.15, 1.6, 1.6), Color = Color3.fromRGB(250, 250, 250) })
		main.CFrame = CFrame.Angles(0, 0, math.pi / 2)
		local food = part({ Name = "Food", Size = Vector3.new(1.1, 0.6, 1.1), Color = Data.dishColor(name), Mesh = Enum.MeshType.Sphere })
		food.CFrame = CFrame.new(0, 0.3, 0)
		food.Parent = m
	elseif look and look.shape == "Cylinder" then
		main = part({ Name = "Body", Shape = Enum.PartType.Cylinder, Size = Vector3.new(look.size.Y, look.size.X, look.size.Z),
			Color = look.color, Material = Enum.Material.Metal })
		main.CFrame = CFrame.new(0, look.size.Y / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		local band = part({ Name = "Label", Size = Vector3.new(look.size.X * 1.02, look.size.Y * 0.5, look.size.Z * 1.02),
			Color = Color3.fromRGB(255, 255, 255), Mesh = Enum.MeshType.Cylinder })
		band.CFrame = CFrame.new(0, look.size.Y / 2, 0) * CFrame.Angles(0, 0, math.pi / 2)
		band.Parent = m
	elseif look and look.shape == "Fish" then
		main = part({ Name = "Body", Size = look.size, Color = look.color, Mesh = Enum.MeshType.Sphere })
		main.CFrame = CFrame.new(0, look.size.Y / 2, 0)
		local tail = part({ Name = "Tail", Wedge = true, Size = Vector3.new(0.1, look.size.Y * 1.2, 0.5), Color = look.color })
		tail.CFrame = CFrame.new(look.size.X / 2 + 0.15, look.size.Y / 2, 0) * CFrame.Angles(0, math.pi / 2, 0)
		tail.Parent = m
		local eye = part({ Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.12, Color = Color3.fromRGB(20, 20, 20) })
		eye.CFrame = CFrame.new(-look.size.X * 0.32, look.size.Y * 0.62, look.size.Z * 0.35)
		eye.Parent = m
	elseif look and look.shape == "Egg" then
		main = part({ Name = "Body", Size = look.size, Color = look.color, Mesh = Enum.MeshType.Sphere })
		main.CFrame = CFrame.new(0, look.size.Y / 2, 0)
	elseif look and look.shape == "Wedge" then
		main = part({ Name = "Body", Wedge = true, Size = look.size, Color = look.color })
		main.CFrame = CFrame.new(0, look.size.Y / 2, 0)
	else
		local size = if look then look.size else Vector3.new(1, 1, 1)
		main = part({ Name = "Body", Size = size, Color = if look then look.color else Color3.fromRGB(200, 200, 200) })
		main.CFrame = CFrame.new(0, size.Y / 2, 0)
		if look and look.label then
			labelOn(main, look.label)
		end
	end
	main.Parent = m
	m.PrimaryPart = main
	return m
end

-- move every part of a model so its pivot lands on cf (keeps the layout)
function Props.place(m: Model, cf: CFrame)
	if not m:GetAttribute("Laid") then
		-- remember each part's offset from the model's first layout
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") then
				p:SetAttribute("Off", p.CFrame)
			end
		end
		m:SetAttribute("Laid", true)
	end
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CFrame = cf * (p:GetAttribute("Off") :: CFrame)
		end
	end
end

---------------------------------------------------------------- helpers' bodies
local SKIN = Color3.fromRGB(240, 200, 170)

export type StaffRig = { model: Model, p: { [string]: BasePart }, kind: string, offs: { [BasePart]: CFrame } }

function Props.staff(name: string): StaffRig
	local m = Instance.new("Model")
	m.Name = name
	local rig: StaffRig = { model = m, p = {}, kind = name, offs = {} }
	local function add(pname: string, props: { [string]: any }, bone: string?)
		local p = part(props)
		p.Name = pname
		p:SetAttribute("Bone", bone or "Body")
		p.Parent = m
		rig.p[pname] = p
		return p
	end
	if name == "MopBot" then
		add("Base", { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.8, 2.6, 2.6), Color = Color3.fromRGB(80, 84, 92) })
		add("BodyTube", { Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.6, 1.8, 1.8), Color = Color3.fromRGB(230, 235, 240),
			Material = Enum.Material.Metal })
		add("Head", { Shape = Enum.PartType.Ball, Size = Vector3.one * 1.9, Color = Color3.fromRGB(230, 235, 240), Material = Enum.Material.Metal })
		add("Visor", { Size = Vector3.new(1.4, 0.45, 0.3), Color = Color3.fromRGB(60, 200, 255), Material = Enum.Material.Neon })
		add("Stick", { Size = Vector3.new(0.18, 3.6, 0.18), Color = Color3.fromRGB(150, 110, 70) }, "ArmR")
		add("Mop", { Size = Vector3.new(1.4, 0.4, 0.8), Color = Color3.fromRGB(220, 220, 200), Material = Enum.Material.Fabric }, "ArmR")
		add("Antenna", { Size = Vector3.new(0.08, 0.8, 0.08), Color = Color3.fromRGB(60, 60, 60) })
		add("Tip", { Shape = Enum.PartType.Ball, Size = Vector3.one * 0.3, Color = Color3.fromRGB(255, 60, 60), Material = Enum.Material.Neon })
	else
		local grandma = name == "Grandma"
		local top = if grandma then Color3.fromRGB(140, 80, 160) else Color3.fromRGB(25, 25, 30)
		local legs = if grandma then Color3.fromRGB(230, 220, 210) else Color3.fromRGB(25, 25, 30)
		add("LegL", { Size = Vector3.new(0.8, 2.2, 0.8), Color = legs }, "LegL")
		add("LegR", { Size = Vector3.new(0.8, 2.2, 0.8), Color = legs }, "LegR")
		add("ShoeL", { Size = Vector3.new(0.85, 0.35, 1.1), Color = Color3.fromRGB(40, 30, 30) }, "LegL")
		add("ShoeR", { Size = Vector3.new(0.85, 0.35, 1.1), Color = Color3.fromRGB(40, 30, 30) }, "LegR")
		add("Torso", { Size = Vector3.new(2, 2.4, 1.1), Color = top })
		add("ArmL", { Size = Vector3.new(0.6, 2.1, 0.6), Color = top }, "ArmL")
		add("ArmR", { Size = Vector3.new(0.6, 2.1, 0.6), Color = top }, "ArmR")
		add("HandL", { Shape = Enum.PartType.Ball, Size = Vector3.one * 0.6, Color = SKIN }, "ArmL")
		add("HandR", { Shape = Enum.PartType.Ball, Size = Vector3.one * 0.6, Color = SKIN }, "ArmR")
		add("Head", { Size = Vector3.new(1.4, 1.5, 1.4), Color = SKIN, Mesh = Enum.MeshType.Sphere })
		add("EyeL", { Shape = Enum.PartType.Ball, Size = Vector3.one * 0.18, Color = Color3.fromRGB(30, 30, 30) })
		add("EyeR", { Shape = Enum.PartType.Ball, Size = Vector3.one * 0.18, Color = Color3.fromRGB(30, 30, 30) })
		add("Smile", { Size = Vector3.new(0.4, 0.06, 0.05), Color = Color3.fromRGB(160, 60, 60) })
		if grandma then
			add("Skirt", { Size = Vector3.new(1.7, 2.3, 1.6), Color = top, Mesh = Enum.MeshType.Cylinder }) -- 1.7 tall once stood up
			add("Apron", { Size = Vector3.new(1.5, 2.6, 0.1), Color = Color3.fromRGB(250, 250, 245) })
			add("Hair", { Size = Vector3.new(1.55, 1.0, 1.55), Color = Color3.fromRGB(200, 200, 205), Mesh = Enum.MeshType.Sphere })
			add("Bun", { Shape = Enum.PartType.Ball, Size = Vector3.one * 0.75, Color = Color3.fromRGB(200, 200, 205) })
			add("GlassL", { Size = Vector3.new(0.4, 0.3, 0.05), Color = Color3.fromRGB(60, 60, 70), Transparency = 0.3 })
			add("GlassR", { Size = Vector3.new(0.4, 0.3, 0.05), Color = Color3.fromRGB(60, 60, 70), Transparency = 0.3 })
		else
			add("Shirt", { Size = Vector3.new(0.7, 2.2, 0.1), Color = Color3.fromRGB(250, 250, 250) })
			add("BowTie", { Size = Vector3.new(0.7, 0.25, 0.12), Color = Color3.fromRGB(180, 20, 30) })
			add("HatBrim", { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.1, 1.9, 1.9), Color = Color3.fromRGB(20, 20, 24) })
			add("HatTop", { Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.2, 1.25, 1.25), Color = Color3.fromRGB(20, 20, 24) })
			add("Monocle", { Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.05, 0.45, 0.45), Color = Color3.fromRGB(230, 200, 90),
				Material = Enum.Material.Metal })
			add("Mustache", { Size = Vector3.new(0.7, 0.12, 0.1), Color = Color3.fromRGB(80, 60, 50) })
		end
	end
	return rig
end

-- pose a helper. state: { walk = 0..1, phase = radians, action = string, t = seconds }
function Props.poseStaff(rig: StaffRig, root: CFrame, s): { [BasePart]: CFrame }
	local p = rig.p
	local out = {}
	local t = s.t or 0
	if rig.kind == "MopBot" then
		local bob = math.sin(t * 6) * 0.05
		out[p.Base] = root * CFrame.new(0, 0.4, 0) * CFrame.Angles(0, 0, math.pi / 2)
		out[p.BodyTube] = root * CFrame.new(0, 2.0 + bob, 0) * CFrame.Angles(0, 0, math.pi / 2)
		out[p.Head] = root * CFrame.new(0, 3.6 + bob, 0) * CFrame.Angles(0, math.sin(t * 1.3) * 0.4, 0)
		out[p.Visor] = out[p.Head] * CFrame.new(0, 0.1, -0.82)
		local sweep = if s.action == "clean" or s.action == "water" then math.sin(t * 10) * 0.5 else math.sin(t * 2) * 0.1
		local arm = root * CFrame.new(0.9, 2.4, -0.6) * CFrame.Angles(-0.5 + sweep * 0.3, sweep, 0)
		out[p.Stick] = arm * CFrame.new(0, -1.2, 0)
		out[p.Mop] = arm * CFrame.new(0, -2.9, 0)
		out[p.Antenna] = out[p.Head] * CFrame.new(0, 1.2, 0)
		out[p.Tip] = out[p.Head] * CFrame.new(0, 1.65, 0)
		return out
	end
	local walk = s.walk or 0
	local swing = math.sin(s.phase or 0) * 0.6 * walk
	local action = s.action or "idle"
	local sitting = action == "knit"
	local bob = math.abs(math.sin(s.phase or 0)) * 0.12 * walk
	local hip = root * CFrame.new(0, 2.25 + bob - (if sitting then 0.4 else 0), 0)
	local function leg(side: number, a: number)
		local legCF = hip * CFrame.new(side * 0.5, 0, 0) * CFrame.Angles(a + (if sitting then 1.4 else 0), 0, 0)
		return legCF * CFrame.new(0, -1.1, 0)
	end
	out[p.LegL] = leg(-1, swing)
	out[p.LegR] = leg(1, -swing)
	out[p.ShoeL] = out[p.LegL] * CFrame.new(0, -1.05, -0.15)
	out[p.ShoeR] = out[p.LegR] * CFrame.new(0, -1.05, -0.15)
	local bend = if action == "pet" or action == "grab" or action == "pour" or action == "water" then 0.35 else 0
	local torso = hip * CFrame.Angles(-bend, 0, 0) * CFrame.new(0, 1.2, 0)
	out[p.Torso] = torso
	local armL, armR = -swing, swing
	if action == "pour" or action == "hand" or action == "grab" or action == "water" or action == "type" then
		armR = -1.3 + (if action == "type" then math.sin(t * 14) * 0.1 else 0)
		armL = if action == "pour" then -1.2 else armL
	elseif action == "pet" then
		armR = -1.4 + math.sin(t * 6) * 0.3
	elseif action == "clean" then
		armR, armL = -1.0 + math.sin(t * 10) * 0.4, -1.0 - math.sin(t * 10) * 0.4
	elseif action == "shoo" then
		armR, armL = -2.6 + math.sin(t * 14) * 0.5, -2.6 - math.sin(t * 14) * 0.5
	elseif sitting then
		armR, armL = -0.9 + math.sin(t * 8) * 0.12, -0.9 - math.sin(t * 8) * 0.12
	end
	local function arm(side: number, a: number)
		return torso * CFrame.new(side * 1.3, 0.95, 0) * CFrame.Angles(a, 0, side * 0.08) * CFrame.new(0, -1.0, 0)
	end
	out[p.ArmL] = arm(-1, armL)
	out[p.ArmR] = arm(1, armR)
	out[p.HandL] = out[p.ArmL] * CFrame.new(0, -1.1, 0)
	out[p.HandR] = out[p.ArmR] * CFrame.new(0, -1.1, 0)
	local head = torso * CFrame.new(0, 2.0, 0) * CFrame.Angles(if action == "pet" then -0.3 else 0, math.sin(t * 0.7) * 0.15, 0)
	out[p.Head] = head
	out[p.EyeL] = head * CFrame.new(-0.3, 0.15, -0.66)
	out[p.EyeR] = head * CFrame.new(0.3, 0.15, -0.66)
	out[p.Smile] = head * CFrame.new(0, -0.3, -0.68)
	if p.Skirt then
		out[p.Skirt] = hip * CFrame.new(0, -0.45, 0) * CFrame.Angles(0, 0, math.pi / 2)
		out[p.Apron] = torso * CFrame.new(0, -0.6, -0.6)
		out[p.Hair] = head * CFrame.new(0, 0.35, 0.08)
		out[p.Bun] = head * CFrame.new(0, 0.7, 0.45)
		out[p.GlassL] = head * CFrame.new(-0.3, 0.15, -0.72)
		out[p.GlassR] = head * CFrame.new(0.3, 0.15, -0.72)
	else
		out[p.Shirt] = torso * CFrame.new(0, 0, -0.56)
		out[p.BowTie] = torso * CFrame.new(0, 1.0, -0.6)
		out[p.HatBrim] = head * CFrame.new(0, 0.72, 0) * CFrame.Angles(0, 0, math.pi / 2)
		out[p.HatTop] = head * CFrame.new(0, 1.3, 0) * CFrame.Angles(0, 0, math.pi / 2)
		out[p.Monocle] = head * CFrame.new(0.3, 0.15, -0.72) * CFrame.Angles(0, math.pi / 2, 0)
		out[p.Mustache] = head * CFrame.new(0, -0.15, -0.7)
	end
	return out
end

---------------------------------------------------------------- party and memorial
function Props.balloon(color: Color3): Model
	local m = Instance.new("Model")
	m.Name = "Balloon"
	local b = part({ Name = "Balloon", Size = Vector3.new(1.6, 2, 1.6), Color = color, Mesh = Enum.MeshType.Sphere, Reflectance = 0.15 })
	b.CFrame = CFrame.new(0, 7, 0)
	b.Parent = m
	local str = part({ Name = "String", Size = Vector3.new(0.05, 6, 0.05), Color = Color3.fromRGB(240, 240, 240) })
	str.CFrame = CFrame.new(0, 3, 0)
	str.Parent = m
	m.PrimaryPart = b
	return m
end

function Props.urn(): Model
	local m = Instance.new("Model")
	m.Name = "Urn"
	local body = part({ Name = "Urn", Size = Vector3.new(0.6, 0.8, 0.6), Color = Color3.fromRGB(40, 40, 46), Material = Enum.Material.Metal,
		Mesh = Enum.MeshType.Sphere })
	body.CFrame = CFrame.new(0, 0.4, 0)
	body.Parent = m
	local lid = part({ Name = "Lid", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.12, 0.45, 0.45), Color = Color3.fromRGB(200, 170, 80),
		Material = Enum.Material.Metal })
	lid.CFrame = CFrame.new(0, 0.82, 0) * CFrame.Angles(0, 0, math.pi / 2)
	lid.Parent = m
	m.PrimaryPart = body
	return m
end

function Props.partyHat(): { BasePart }
	local list = {}
	for i = 1, 4 do
		local r = 1.0 - (i - 1) * 0.24
		local c = part({ Name = "Hat" .. i, Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.32, r, r),
			Color = if i % 2 == 0 then Color3.fromRGB(255, 220, 60) else Color3.fromRGB(240, 70, 140) })
		table.insert(list, c)
	end
	local pom = part({ Name = "Pom", Shape = Enum.PartType.Ball, Size = Vector3.one * 0.35, Color = Color3.fromRGB(255, 255, 255) })
	table.insert(list, pom)
	return list
end

return Props
