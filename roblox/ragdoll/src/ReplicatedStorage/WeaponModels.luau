--!strict
-- The 3D model of each weapon, built from parts. WeaponModels.tool(id) -> a Tool (the server gives these out);
-- WeaponModels.model(id) -> a Model of the same parts (the client puts these in the shop and hotbar icons).
-- Every model is built around its Handle, the bit your hand holds: guns point along the Handle's -Z (forward),
-- swung weapons rise along its +Y.

local Weapons = require(script.Parent:WaitForChild("Weapons"))

local WeaponModels = {}

-- each part: { shape, size, offset from handle, colour, material, name? }
type Spec = { any }

local C = Color3.fromRGB
local M = Enum.Material
local CF = CFrame.new
local ANG = CFrame.Angles
local R90 = math.rad(90)

local WOOD, DARKWOOD = C(170, 122, 72), C(110, 74, 44)
local STEEL, GUNMETAL, BLACK = C(170, 172, 178), C(58, 60, 66), C(28, 28, 30)
local GRIP = C(36, 34, 32)

-- each: handle size, handle colour/material, extra parts, grip offset, muzzle offset (guns)
local DEFS: { [string]: any } = {
	fists = {
		handle = { Vector3.new(0.6, 0.6, 0.6), BLACK, M.SmoothPlastic, 1 },
		parts = {},
		grip = CF(0, 0, 0),
	},
	bat = {
		handle = { Vector3.new(0.28, 1.2, 0.28), GRIP, M.Fabric },
		parts = {
			{ "Cylinder", Vector3.new(1.3, 0.34, 0.34), CF(0, 1.2, 0) * ANG(0, 0, R90), WOOD, M.Wood },
			{ "Cylinder", Vector3.new(1.4, 0.46, 0.46), CF(0, 2.5, 0) * ANG(0, 0, R90), WOOD, M.Wood },
			{ "Ball", Vector3.new(0.46, 0.46, 0.46), CF(0, 3.2, 0), WOOD, M.Wood },
			{ "Cylinder", Vector3.new(0.12, 0.42, 0.42), CF(0, -0.6, 0) * ANG(0, 0, R90), GRIP, M.Fabric },
		},
		grip = CF(0, -0.15, 0),
	},
	sledge = {
		handle = { Vector3.new(0.3, 1.4, 0.3), DARKWOOD, M.Wood },
		parts = {
			{ "Cylinder", Vector3.new(2.2, 0.3, 0.3), CF(0, 1.7, 0) * ANG(0, 0, R90), DARKWOOD, M.Wood },
			{ "Block", Vector3.new(0.9, 0.9, 2.0), CF(0, 3.0, 0), GUNMETAL, M.Metal },
			{ "Block", Vector3.new(1.0, 1.0, 0.12), CF(0, 3.0, -1.0), STEEL, M.Metal },
			{ "Block", Vector3.new(1.0, 1.0, 0.12), CF(0, 3.0, 1.0), STEEL, M.Metal },
		},
		grip = CF(0, -0.3, 0),
	},
	katana = {
		handle = { Vector3.new(0.22, 1.1, 0.26), C(30, 24, 30), M.Fabric },
		parts = {
			{ "Block", Vector3.new(0.75, 0.08, 0.55), CF(0, 0.6, 0), C(160, 128, 60), M.Metal },
			{ "Block", Vector3.new(0.06, 3.6, 0.34), CF(0, 2.45, 0), C(220, 224, 230), M.Metal },
			{ "Wedge", Vector3.new(0.06, 0.5, 0.34), CF(0, 4.5, 0), C(220, 224, 230), M.Metal },
		},
		grip = CF(0, -0.1, 0),
	},
	pistol = {
		handle = { Vector3.new(0.32, 0.9, 0.45), BLACK, M.SmoothPlastic },
		parts = {
			{ "Block", Vector3.new(0.36, 0.42, 1.6), CF(0, 0.55, -0.45), GUNMETAL, M.Metal },
			{ "Block", Vector3.new(0.3, 0.12, 0.25), CF(0, 0.15, -0.35), BLACK, M.Metal },
			{ "Cylinder", Vector3.new(0.2, 0.18, 0.18), CF(0, 0.6, -1.3) * ANG(0, R90, 0), BLACK, M.Metal },
		},
		grip = CF(0, -0.2, 0),
		muzzle = CF(0, 0.6, -1.4),
	},
	shotgun = {
		handle = { Vector3.new(0.3, 0.8, 0.5), DARKWOOD, M.Wood },
		parts = {
			{ "Block", Vector3.new(0.34, 0.5, 2.2), CF(0, 0.45, 1.0) * ANG(math.rad(-8), 0, 0), DARKWOOD, M.Wood },
			{ "Block", Vector3.new(0.38, 0.42, 1.2), CF(0, 0.55, -0.6), GUNMETAL, M.Metal },
			{ "Cylinder", Vector3.new(2.4, 0.22, 0.22), CF(0, 0.66, -2.3) * ANG(0, R90, 0), BLACK, M.Metal },
			{ "Cylinder", Vector3.new(1.4, 0.26, 0.26), CF(0, 0.38, -1.8) * ANG(0, R90, 0), DARKWOOD, M.Wood },
		},
		grip = CF(0, -0.2, 0.2),
		muzzle = CF(0, 0.66, -3.5),
	},
	grabber = {
		handle = { Vector3.new(0.32, 0.85, 0.45), C(40, 44, 52), M.SmoothPlastic },
		parts = {
			{ "Block", Vector3.new(0.6, 0.6, 1.5), CF(0, 0.55, -0.5), C(222, 226, 232), M.SmoothPlastic },
			{ "Cylinder", Vector3.new(0.5, 0.75, 0.75), CF(0, 0.55, -1.4) * ANG(0, R90, 0), C(40, 44, 52), M.Metal },
			{ "Cylinder", Vector3.new(0.08, 0.6, 0.6), CF(0, 0.55, -1.68) * ANG(0, R90, 0), C(80, 220, 255), M.Neon, "Glow" },
			{ "Block", Vector3.new(0.62, 0.14, 0.9), CF(0, 0.92, -0.35), C(80, 220, 255), M.Neon, "Glow" },
		},
		grip = CF(0, -0.2, 0),
		muzzle = CF(0, 0.55, -1.75),
	},
	grenade = {
		handle = { Vector3.new(0.85, 0.85, 0.85), C(58, 74, 46), M.Metal, 0, "Ball" },
		parts = {
			{ "Block", Vector3.new(0.3, 0.3, 0.3), CF(0, 0.5, 0), GUNMETAL, M.Metal },
			{ "Block", Vector3.new(0.12, 0.6, 0.2), CF(0.2, 0.35, 0) * ANG(0, 0, math.rad(-20)), STEEL, M.Metal },
		},
		grip = CF(0, 0, 0),
	},
	medkit = {
		handle = { Vector3.new(1.4, 1.0, 0.5), C(236, 236, 236), M.SmoothPlastic },
		parts = {
			{ "Block", Vector3.new(0.7, 0.2, 0.06), CF(0, 0, -0.27), C(210, 30, 36), M.SmoothPlastic },
			{ "Block", Vector3.new(0.2, 0.7, 0.06), CF(0, 0, -0.27), C(210, 30, 36), M.SmoothPlastic },
			{ "Block", Vector3.new(0.7, 0.14, 0.2), CF(0, 0.57, 0), GRIP, M.SmoothPlastic },
		},
		grip = CF(0, 0.45, 0),
	},
	gust = {
		handle = { Vector3.new(0.34, 0.9, 0.5), C(40, 40, 44), M.SmoothPlastic },
		parts = {
			{ "Cylinder", Vector3.new(2.6, 1.1, 1.1), CF(0, 0.7, -0.9) * ANG(0, R90, 0), C(232, 186, 40), M.SmoothPlastic },
			{ "Cylinder", Vector3.new(0.5, 1.5, 1.5), CF(0, 0.7, -2.3) * ANG(0, R90, 0), C(40, 40, 44), M.Metal },
			{ "Cylinder", Vector3.new(0.1, 1.2, 1.2), CF(0, 0.7, -2.56) * ANG(0, R90, 0), C(20, 20, 22), M.SmoothPlastic },
		},
		grip = CF(0, -0.2, 0.2),
		muzzle = CF(0, 0.7, -2.6),
	},
	rocket = {
		handle = { Vector3.new(0.32, 0.8, 0.45), BLACK, M.SmoothPlastic },
		parts = {
			{ "Cylinder", Vector3.new(4.4, 0.8, 0.8), CF(0, 0.75, -0.6) * ANG(0, R90, 0), C(78, 92, 62), M.Metal },
			{ "Cylinder", Vector3.new(0.3, 1.0, 1.0), CF(0, 0.75, -2.75) * ANG(0, R90, 0), C(40, 44, 36), M.Metal },
			{ "Block", Vector3.new(0.2, 0.35, 0.4), CF(-0.35, 1.25, -0.4), BLACK, M.Metal },
		},
		grip = CF(0, -0.2, 0.3),
		muzzle = CF(0, 0.75, -3.0),
	},
}

local function makePart(shape: string, size: Vector3, color: Color3, mat: Enum.Material): BasePart
	local p: BasePart
	if shape == "Wedge" then
		p = Instance.new("WedgePart")
	else
		local q = Instance.new("Part")
		if shape == "Cylinder" then
			q.Shape = Enum.PartType.Cylinder
		elseif shape == "Ball" then
			q.Shape = Enum.PartType.Ball
		end
		p = q
	end
	p.Size = size
	p.Color = color
	p.Material = mat
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	return p
end

-- the parts of a weapon around a handle at `origin`
local function build(id: string, origin: CFrame): (BasePart, { BasePart }, any)
	local def = DEFS[id]
	local h = def.handle
	local handle = makePart(h[5] or "Block", h[1], h[2], h[3])
	handle.Name = "Handle"
	handle.Transparency = h[4] or 0
	handle.CFrame = origin
	local extra = {}
	for _, s in def.parts do
		local p = makePart(s[1], s[2], s[4], s[5])
		p.Name = s[6] or "Piece"
		p.CFrame = origin * s[3]
		table.insert(extra, p)
	end
	return handle, extra, def
end

function WeaponModels.tool(id: string): Tool
	local w = Weapons.BY_ID[id]
	local tool = Instance.new("Tool")
	tool.Name = w.name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool.ToolTip = w.blurb
	tool:SetAttribute("WeaponId", id)
	local handle, extra, def = build(id, CFrame.new())
	handle.Parent = tool
	for _, p in extra do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = handle
		weld.Part1 = p
		weld.Parent = p
		p.Parent = tool
	end
	if def.muzzle then
		local a = Instance.new("Attachment")
		a.Name = "Muzzle"
		a.CFrame = def.muzzle
		a.Parent = handle
	end
	tool.Grip = def.grip
	return tool
end

-- a display model (no tool, no welds), its handle at the origin
function WeaponModels.model(id: string): Model
	local m = Instance.new("Model")
	m.Name = id
	local handle, extra = build(id, CFrame.new())
	handle.Anchored = true
	handle.Parent = m
	for _, p in extra do
		p.Anchored = true
		p.Parent = m
	end
	m.PrimaryPart = handle
	return m
end

return WeaponModels
