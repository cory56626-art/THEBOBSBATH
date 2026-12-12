--!strict
-- What a dummy looks like: a crash-test dummy, not a blocky avatar. The R15 parts stay as they are for physics (their
-- joints, collisions and masses are the ragdoll's) but go invisible; each carries a shell of rounded pieces welded
-- to it: an egg-shaped head with a moulded face and target markers, a ribbed rubber neck and lumbar spine, a chest,
-- a pelvis, rounded limbs, black joint balls with steel bolts at the shoulders, elbows and knees, mitts and shoes.
--   DummyBody.build(model)             once, on the template (clones carry the shell)
--   DummyBody.paint(model, look, id)   colours a clone: look = { body, joint, marker }; id = the marker image
-- Every shell piece is massless and can't collide, be touched or be hit by a ray, so physics and aiming still see
-- only the body parts. Each body part gets a SkinInset attribute: how far inside its box the skin is on each axis,
-- so wounds (Fx) can be painted on the skin rather than on the box.

local DummyBody = {}

local V = Vector3.new
local CF = CFrame.new
local UPRIGHT = CFrame.Angles(0, 0, math.rad(90)) -- a cylinder lies along X: this stands it up along Y

type Piece = { role: string, shape: string, size: Vector3, at: CFrame, axis: string? }

local function ball(role: string, size: Vector3, at: Vector3): Piece
	return { role = role, shape = "ball", size = size, at = CF(at) }
end
-- an upright cylinder: diameter d, length h, centred at
local function rod(role: string, d: number, h: number, at: Vector3): Piece
	return { role = role, shape = "cyl", size = V(h, d, d), at = CF(at) * UPRIGHT, axis = "y" }
end
-- a cylinder lying along X (bolts, the shoulder yoke)
local function bar(role: string, d: number, len: number, at: Vector3): Piece
	return { role = role, shape = "cyl", size = V(len, d, d), at = CF(at), axis = "x" }
end
local function plate(face: Enum.NormalId, size: Vector3, at: Vector3): Piece
	return { role = "marker:" .. face.Name, shape = "block", size = size, at = CF(at) }
end

-- the sizes the shell was drawn against (Roblox's default R15 body); a body built at other proportions scales it
local REF: { [string]: Vector3 } = {
	Head = V(1.159, 1.182, 1.161),
	UpperTorso = V(1.943, 1.698, 1.004),
	LowerTorso = V(1.991, 0.401, 1.004),
	UpperArm = V(1.001, 1.242, 1.002),
	LowerArm = V(1.001, 1.118, 1.002),
	Hand = V(0.984, 0.316, 1.028),
	UpperLeg = V(0.993, 1.363, 0.973),
	LowerLeg = V(0.993, 1.301, 0.973),
	Foot = V(1.009, 0.312, 1.001),
}

-- part-local, measured against Roblox's default R15 body (Head 1.16 x 1.18 x 1.16, UpperTorso 1.94 x 1.70 x 1.00 ...)
local function arm(): ({ Piece }, { Piece }, { Piece })
	local upper = {
		ball("skin", V(0.74, 0.62, 0.72), V(0, 0.3, 0)), -- the deltoid
		rod("skin", 0.6, 0.74, V(0, -0.02, 0)),
		ball("joint", V(0.52, 0.52, 0.52), V(0, -0.35, 0)), -- elbow
		bar("metal", 0.18, 0.6, V(0, -0.35, 0)), -- its bolt
	}
	local lower = {
		ball("skin", V(0.6, 0.56, 0.6), V(0, 0.08, 0)),
		rod("skin", 0.5, 0.72, V(0, -0.16, 0)),
		rod("joint", 0.44, 0.12, V(0, -0.5, 0)), -- wrist
	}
	local hand = {
		ball("skin", V(0.36, 0.62, 0.5), V(0, -0.16, -0.02)), -- a mitt
		ball("skin", V(0.16, 0.3, 0.17), V(0, -0.03, -0.24)), -- the thumb
	}
	return upper, lower, hand
end

local function leg(): ({ Piece }, { Piece }, { Piece })
	local upper = {
		ball("skin", V(0.86, 0.92, 0.86), V(0, 0.2, 0)),
		rod("skin", 0.7, 0.75, V(0, -0.1, 0)),
		ball("joint", V(0.56, 0.56, 0.56), V(0, -0.45, 0)), -- knee
		bar("metal", 0.2, 0.64, V(0, -0.45, 0)),
		ball("skin", V(0.4, 0.38, 0.22), V(0, -0.42, -0.29)), -- kneecap
	}
	local lower = {
		ball("skin", V(0.66, 0.62, 0.72), V(0, 0.14, 0.05)), -- calf
		rod("skin", 0.56, 0.96, V(0, -0.1, 0)),
		rod("joint", 0.46, 0.12, V(0, -0.58, 0)), -- ankle
	}
	local foot = {
		ball("shoe", V(0.74, 0.44, 1.2), V(0, 0, -0.16)),
		ball("sole", V(0.78, 0.16, 1.22), V(0, -0.1, -0.16)),
	}
	return upper, lower, foot
end

local ua, la, hand = arm()
local ul, ll, foot = leg()

local SHELL: { [string]: { Piece } } = {
	Head = {
		ball("skin", V(1.04, 1.12, 1.12), V(0, 0.06, 0.03)), -- the skull
		ball("skin", V(0.86, 0.9, 0.62), V(0, -0.1, -0.3)), -- the face
		ball("skin", V(0.62, 0.34, 0.46), V(0, -0.4, -0.26)), -- jaw and chin
		ball("skin", V(0.15, 0.24, 0.2), V(0, -0.08, -0.6)), -- nose
		ball("skin", V(0.8, 0.14, 0.22), V(0, 0.12, -0.5)), -- brow
		ball("eye", V(0.18, 0.1, 0.06), V(-0.2, 0.03, -0.585)),
		ball("eye", V(0.18, 0.1, 0.06), V(0.2, 0.03, -0.585)),
		rod("joint", 0.44, 0.42, V(0, -0.66, 0.04)), -- the rubber neck
		rod("joint", 0.52, 0.07, V(0, -0.56, 0.04)),
		rod("joint", 0.52, 0.07, V(0, -0.74, 0.04)),
		plate(Enum.NormalId.Left, V(0.02, 0.46, 0.46), V(-0.535, 0.04, 0.03)),
		plate(Enum.NormalId.Right, V(0.02, 0.46, 0.46), V(0.535, 0.04, 0.03)),
	},
	UpperTorso = {
		bar("skin", 0.66, 1.5, V(0, 0.47, 0.02)), -- shoulder yoke
		ball("skin", V(1.62, 1.36, 1.0), V(0, 0.12, 0)), -- chest
		rod("joint", 0.62, 0.12, V(0, 0.86, 0.02)), -- collar
		rod("joint", 0.92, 0.56, V(0, -0.66, 0.04)), -- lumbar spine
		rod("metal", 0.98, 0.06, V(0, -0.52, 0.04)),
		rod("metal", 0.98, 0.06, V(0, -0.78, 0.04)),
		ball("joint", V(0.56, 0.56, 0.56), V(-0.9, 0.6, 0)), -- shoulders
		ball("joint", V(0.56, 0.56, 0.56), V(0.9, 0.6, 0)),
		plate(Enum.NormalId.Front, V(0.42, 0.42, 0.02), V(0, 0.18, -0.505)),
	},
	LowerTorso = {
		ball("skin", V(1.62, 0.8, 1.0), V(0, -0.16, 0.02)), -- pelvis
		plate(Enum.NormalId.Left, V(0.02, 0.3, 0.3), V(-0.82, -0.16, 0)),
		plate(Enum.NormalId.Right, V(0.02, 0.3, 0.3), V(0.82, -0.16, 0)),
	},
	LeftUpperArm = ua,
	RightUpperArm = ua,
	LeftLowerArm = la,
	RightLowerArm = la,
	LeftHand = hand,
	RightHand = hand,
	LeftUpperLeg = ul,
	RightUpperLeg = ul,
	LeftLowerLeg = ll,
	RightLowerLeg = ll,
	LeftFoot = foot,
	RightFoot = foot,
}

-- how far inside each body part's box the skin is, per axis (for wounds)
local INSET: { [string]: Vector3 } = {
	Head = V(0.06, 0, -0.03),
	UpperTorso = V(0.16, 0, 0),
	LowerTorso = V(0.18, 0, 0),
	UpperArm = V(0.2, 0, 0.2),
	LowerArm = V(0.25, 0, 0.25),
	Hand = V(0.31, 0, 0.26),
	UpperLeg = V(0.1, 0, 0.09),
	LowerLeg = V(0.2, 0, 0.14),
	Foot = V(0.13, 0, 0),
}

-- a piece's size and place on a body part s times the reference size (per axis, in the part's space)
local function fit(pc: Piece, s: Vector3): (Vector3, CFrame)
	local size = pc.size
	if pc.axis == "y" then -- upright cylinder: its X is the part's Y
		local d = (s.X + s.Z) / 2
		size = V(size.X * s.Y, size.Y * d, size.Z * d)
	elseif pc.axis == "x" then
		local d = (s.Y + s.Z) / 2
		size = V(size.X * s.X, size.Y * d, size.Z * d)
	elseif pc.shape == "block" then -- a marker sheet: keep it thin, and square
		local k = math.min(s.X, s.Y, s.Z)
		size = V(math.max(size.X * k, 0.02), math.max(size.Y * k, 0.02), math.max(size.Z * k, 0.02))
		size = V(if pc.size.X <= 0.02 then 0.02 else size.X, if pc.size.Y <= 0.02 then 0.02 else size.Y,
			if pc.size.Z <= 0.02 then 0.02 else size.Z)
	else
		size = size * s
	end
	return size, CFrame.new(pc.at.Position * s) * pc.at.Rotation
end

local function make(body: BasePart, pc: Piece, s: Vector3): BasePart
	local size, at = fit(pc, s)
	local p = Instance.new("Part")
	p.Name = "Shell"
	p:SetAttribute("Role", pc.role)
	p.Size = size
	if pc.shape == "cyl" then
		p.Shape = Enum.PartType.Cylinder
	elseif pc.shape == "ball" then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = false
	p.CFrame = body.CFrame * at
	local w = Instance.new("Weld")
	w.Part0 = body
	w.Part1 = p
	w.C0 = at
	w.Parent = p
	p.Parent = body
	return p
end

function DummyBody.build(model: Model)
	for name, pieces in SHELL do
		local body = model:FindFirstChild(name)
		if body and body:IsA("BasePart") then
			local kind = name:gsub("^Left", ""):gsub("^Right", "")
			local ref = REF[kind] or body.Size
			local s = body.Size / ref
			for _, pc in pieces do
				make(body, pc, s)
			end
			body:SetAttribute("SkinInset", (INSET[kind] or Vector3.zero) * s)
		end
	end
end

local METAL = Color3.fromRGB(168, 172, 178)
local SHOE = Color3.fromRGB(36, 36, 38)
local SOLE = Color3.fromRGB(22, 22, 24)

function DummyBody.paint(model: Model, look: any, markerId: string?)
	local eye = (look.body :: Color3):Lerp(Color3.new(0, 0, 0), 0.32)
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
			p.Transparency = 1 -- the box stays for physics; the shell is what's seen
			for _, s in p:GetChildren() do
				if not (s:IsA("BasePart") and s.Name == "Shell") then
					continue
				end
				local role = s:GetAttribute("Role") :: string
				if role == "skin" then
					s.Color = look.body
					s.Material = Enum.Material.SmoothPlastic
				elseif role == "eye" then
					s.Color = eye
					s.Material = Enum.Material.SmoothPlastic
				elseif role == "joint" then
					s.Color = look.joint
					s.Material = Enum.Material.Rubber
				elseif role == "metal" then
					s.Color = METAL
					s.Material = Enum.Material.Metal
				elseif role == "shoe" or role == "sole" then
					s.Color = if role == "shoe" then SHOE else SOLE
					s.Material = Enum.Material.Rubber
				elseif role:sub(1, 7) == "marker:" then
					s.Transparency = 1
					if markerId and markerId ~= "" and look.marker then
						local d = Instance.new("Decal")
						d.Name = "Marker"
						d.Texture = markerId
						d.Face = (Enum.NormalId :: any)[role:sub(8)]
						d.Parent = s
					end
				end
			end
		end
	end
end

return DummyBody
