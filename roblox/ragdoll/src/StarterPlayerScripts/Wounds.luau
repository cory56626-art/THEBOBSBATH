--!strict
-- The marks a dummy carries: bullet holes, cuts, scorches and bruises, on its real surface (Skin), on this client only.
--   Wounds.add(model, part, pos, kind, amount, dir)   -- where the server says it was hit (world), which way it was going
--   Wounds.leak(model) -> pos?, normal?               -- one of the wounds it leaks from
--   Wounds.clear(model)                               -- patched up
-- A mark is one or two flat, rounded blobs welded to the body part, sunk halfway into the skin.
local RS = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Skin = require(RS:WaitForChild("Skin"))
local Bits = require(script.Parent:WaitForChild("Bits"))

local Wounds = {}

local MAX = 18 -- per dummy
local SOOT = Color3.fromRGB(30, 25, 22)

type Mark = { part: BasePart, at: Vector3, n: Vector3, blobs: { BasePart }, leaks: boolean }
local marks: { [Model]: { Mark } } = {}

local function rnd(a: number, b: number): number
	return a + math.random() * (b - a)
end

-- a flat blob on the skin: `size` across, along and thick, its long side turned `spin` round the normal
local function blob(part: BasePart, at: Vector3, n: Vector3, along: Vector3?, size: Vector3, color: Color3, clear: number): BasePart
	local p = Instance.new("Part")
	p.Name = "Mark"
	p.Size = size
	p.Color = color
	p.Transparency = clear
	p.Material = Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Massless = true
	local shape = Instance.new("SpecialMesh")
	shape.MeshType = Enum.MeshType.Sphere
	shape.Parent = p
	-- Y out of the skin, Z along
	local z = along
	if not z or z:Cross(n).Magnitude < 0.05 then
		local any = if math.abs(n.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
		z = CFrame.fromAxisAngle(n, rnd(0, math.pi * 2)) * n:Cross(any)
	end
	local x = n:Cross(z :: Vector3).Unit
	local cf = CFrame.fromMatrix(at, x, n)
	p.CFrame = part.CFrame * cf
	local w = Instance.new("Weld")
	w.Part0 = part
	w.Part1 = p
	w.C0 = cf
	w.Parent = p
	p.Parent = part
	return p
end

function Wounds.add(model: Model, part: BasePart, pos: Vector3, kind: string, amount: number, dir: Vector3?)
	if part.Name == "HumanoidRootPart" or ((kind == "blunt" or kind == "impact") and amount < 18) then
		return
	end
	local list = marks[model]
	if not list then
		list = {}
		marks[model] = list
		model.Destroying:Once(function()
			marks[model] = nil
		end)
	end
	if #list >= MAX then
		return
	end
	local look = Bits.of(model)
	local who = model:GetAttribute("Character") :: string?
	local size = part.Size
	local ld = if dir and dir.Magnitude > 0.01 and kind ~= "blast" then part.CFrame:VectorToObjectSpace(dir) else nil
	local at, n = Skin.snap(who, part.Name, size, part.CFrame:PointToObjectSpace(pos), ld)
	-- another mark right there: a hole in a hole shows nothing new
	for _, m in list do
		if m.part == part and (m.at - at).Magnitude < 0.09 then
			return
		end
	end
	local thin = math.min(size.X, size.Z) -- how wide a mark fits: a forearm takes smaller ones than a chest
	local blobs = {}
	local open = kind == "bullet" or kind == "cut" or kind == "blast"
	if kind == "bullet" then
		local w = math.min(0.27, thin * 0.5) * rnd(0.85, 1.15)
		table.insert(blobs, blob(part, at, n, nil, Vector3.new(w, 0.07, w * rnd(1, 1.3)), look.mark, 0))
		local core = blob(part, at + n * 0.012, n, nil, Vector3.new(w * 0.45, 0.07, w * 0.45), look.core, 0)
		table.insert(blobs, core)
		if look.hot then
			-- metal: the hole glows, and cools
			core.Color = look.hot
			core.Material = Enum.Material.Neon
			TweenService:Create(core, TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Color = look.core }):Play()
			task.delay(1.6, function()
				core.Material = Enum.Material.SmoothPlastic
			end)
		end
	elseif kind == "cut" then
		-- a slash follows the body round: three short pieces, each on the skin
		local any = if math.abs(n.Y) < 0.9 then Vector3.yAxis else Vector3.xAxis
		local along = CFrame.fromAxisAngle(n, math.rad(rnd(35, 145))) * n:Cross(any).Unit
		local step = math.min(0.17, thin * 0.24)
		for k = -1, 1 do
			local a2, n2 = Skin.snap(who, part.Name, size, at + along * step * k)
			if k == 0 or (a2 - at).Magnitude < step * 1.6 then
				local t = along - n2 * along:Dot(n2)
				local w = if k == 0 then 0.075 else 0.055
				table.insert(blobs, blob(part, a2, n2, t, Vector3.new(w, 0.06, step * 1.9), look.mark, 0))
				if k == 0 then
					table.insert(blobs, blob(part, a2 + n2 * 0.012, n2, t, Vector3.new(w * 0.45, 0.06, step * 1.4), look.core, 0))
				end
			end
		end
	elseif kind == "blast" then
		local w = math.min(0.55, thin * 0.8) * rnd(0.85, 1.1)
		table.insert(blobs, blob(part, at, n, nil, Vector3.new(w, 0.06, w * rnd(0.7, 1)), SOOT, 0.2))
		table.insert(blobs, blob(part, at + n * 0.01, n, nil, Vector3.new(w * 0.35, 0.06, w * 0.3), look.mark, 0))
	else
		-- a bruise (or a dent), darker the harder it was
		local w = math.min(0.42, thin * 0.65)
		table.insert(blobs, blob(part, at, n, nil, Vector3.new(w, 0.045, w * rnd(0.75, 1)), look.bruise, math.clamp(0.8 - amount / 110, 0.3, 0.75)))
	end
	table.insert(list, { part = part, at = at, n = n, blobs = blobs, leaks = open })
end

-- one of the wounds it leaks from: where in the world, and which way the skin faces
function Wounds.leak(model: Model): (Vector3?, Vector3?)
	local list = marks[model]
	if not list then
		return nil, nil
	end
	local n, pick = 0, nil :: Mark?
	for _, m in list do
		if m.leaks and m.part.Parent then
			n += 1
			if math.random(n) == 1 then
				pick = m
			end
		end
	end
	if not pick then
		return nil, nil
	end
	return pick.part.CFrame:PointToWorldSpace(pick.at), pick.part.CFrame:VectorToWorldSpace(pick.n)
end

function Wounds.clear(model: Model)
	for _, m in marks[model] or {} do
		for _, b in m.blobs do
			b:Destroy()
		end
	end
	marks[model] = nil
end

return Wounds
