-- Build Test Site 7 inside Roblox and export it for tools/preview.py: every visible part (shape, place, size,
-- colour, material, textures, decals, signs), the wires, a height-and-material scan of the terrain, the sun.
local SSS = game:GetService("ServerScriptService")
local HttpService = game:GetService("HttpService")
local Lighting = game:GetService("Lighting")

local MapBuild = require(SSS:WaitForChild("MapBuild"))
local t0 = os.clock()
local map = MapBuild.build()
local buildTime = os.clock() - t0

-- a line-up of dummies, one of each look, on the plaza in front of the spawn (for the "dummies" view)
local dummyFolder = Instance.new("Folder")
dummyFolder.Name = "Dummies"
dummyFolder.Parent = workspace
pcall(function()
	local Assets = require(game:GetService("ReplicatedStorage"):WaitForChild("Assets"))
	local Dummies = require(SSS:WaitForChild("Dummies"))
	local dm = Dummies.new({ folder = dummyFolder, spawns = { CFrame.new(0, 0.2, 118) }, zones = {}, stock = 0,
		fx = function() end, reward = function() end, shove = function() end, notify = function() end,
		markerDecal = if Assets.marker ~= "" then Assets.marker else nil })
	for i = 1, 5 do
		local d = dm:spawn(CFrame.new(-6 + (i - 1) * 5, 0.2, 121), i)
		if d then
			d.model:SetAttribute("Preview", true)
		end
	end
end)

local function r2(x: number): number
	return math.floor(x * 100 + 0.5) / 100
end
local function hex(c: Color3): string
	return string.format("%02x%02x%02x", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5),
		math.floor(c.B * 255 + 0.5))
end

local parts = {}
local wires = {}
local count = 0
for _, folder in { map.folder, map.props, dummyFolder } do
	for _, p in folder:GetDescendants() do
		if p:IsA("BasePart") then
			count += 1
			local skins = {}
			for _, c in p:GetChildren() do
				if c:IsA("Texture") then
					table.insert(skins, { k = "t", id = c.Texture, f = c.Face.Name, u = c.StudsPerTileU, v = c.StudsPerTileV,
						c = hex(c.Color3), a = c.Transparency })
				elseif c:IsA("Decal") then
					table.insert(skins, { k = "d", id = c.Texture, f = c.Face.Name, c = hex(c.Color3), a = c.Transparency })
				elseif c:IsA("SurfaceGui") then
					local l = c:FindFirstChildOfClass("TextLabel")
					if l then
						table.insert(skins, { k = "s", f = c.Face.Name, text = l.Text, c = hex(l.TextColor3),
							bg = if l.BackgroundTransparency < 1 then hex(l.BackgroundColor3) else nil })
					end
				elseif c:IsA("Beam") and c.Attachment0 and c.Attachment1 then
					local a0, a1 = c.Attachment0.WorldCFrame, c.Attachment1.WorldCFrame
					table.insert(wires, { a0.Position.X, a0.Position.Y, a0.Position.Z, a0.RightVector.X, a0.RightVector.Y,
						a0.RightVector.Z, c.CurveSize0, a1.Position.X, a1.Position.Y, a1.Position.Z, a1.RightVector.X,
						a1.RightVector.Y, a1.RightVector.Z, c.CurveSize1 })
				end
			end
			if p.Transparency < 0.99 or #skins > 0 then
				local shape = "Block"
				if p:IsA("Part") then
					shape = p.Shape.Name
				elseif p:IsA("TrussPart") then
					shape = "Truss"
				elseif p:IsA("WedgePart") then
					shape = "Wedge"
				elseif p:IsA("SpawnLocation") then
					shape = "Block"
				end
				local m = p:FindFirstChildOfClass("SpecialMesh")
				local scale = nil
				if m and m.MeshType == Enum.MeshType.Sphere then
					shape = "Sphere"
					scale = { m.Scale.X, m.Scale.Y, m.Scale.Z }
				end
				local cf = p.CFrame
				local x, y, z, a, b, c, d, e, f, g, h, i = cf:GetComponents()
				table.insert(parts, {
					shape,
					r2(x), r2(y), r2(z),
					r2(a), r2(b), r2(c), r2(d), r2(e), r2(f), r2(g), r2(h), r2(i),
					r2(p.Size.X), r2(p.Size.Y), r2(p.Size.Z),
					hex(p.Color), p.Material.Name, r2(p.Transparency), r2(p.Reflectance),
					if #skins > 0 then skins else 0,
					scale or 0,
					p.Name,
				})
			end
		end
	end
end

-- terrain: from above, every STEP studs over the square, the height of the first thing that isn't a part.
-- Fresh voxels only join the collision world on the next frame, so a scan straight after the build sees nothing.
task.wait(0.5)
local STEP = 12
local HALF = 1560
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }
local mats = {}
local matIndex = {}
local rows = {}
local n = math.floor(HALF * 2 / STEP) + 1
for j = 0, n - 1 do
	local row = table.create(n)
	local z = -HALF + j * STEP
	for i = 0, n - 1 do
		local x = -HALF + i * STEP
		local r = workspace:Raycast(Vector3.new(x, 500, z), Vector3.new(0, -560, 0), params)
		local hgt = if r then r.Position.Y else -16
		local mname = if r then r.Material.Name else "Air"
		local mi = matIndex[mname]
		if not mi then
			table.insert(mats, mname)
			mi = #mats - 1
			matIndex[mname] = mi
		end
		-- three hex digits of height in half-studs (offset 512), one of material
		row[i + 1] = string.format("%03x%x", math.clamp(math.floor(hgt * 2 + 512 + 0.5), 0, 4095), mi)
	end
	rows[j + 1] = table.concat(row)
end

local T = workspace.Terrain
local tmat = {}
for _, name in mats do
	local ok, c = pcall(function()
		return T:GetMaterialColor((Enum.Material :: any)[name])
	end)
	tmat[name] = if ok then hex(c) else "c8a878"
end

local sun = Lighting:GetSunDirection()
return HttpService:JSONEncode({
	buildTime = buildTime,
	partCount = count,
	parts = parts,
	wires = wires,
	terrain = { step = STEP, half = HALF, n = n, rows = rows, mats = mats, colors = tmat },
	sun = { sun.X, sun.Y, sun.Z },
	clock = Lighting.ClockTime,
})
