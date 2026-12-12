-- Test Site 7 alive, on this client only (nothing here touches the game):
--   * models with a Spin attribute (rad/s) turn about their own up axis: the radar on the bunker
--   * parts with a Blink attribute (a period, s) flash: aviation lights, beacons, kiosk lamps, the camera's red light
--   * tumbleweeds roll across the site on the wind now and then
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local map = workspace:WaitForChild("Map", 60)
if not map then
	return
end

local spinners: { { model: Model, speed: number, pivot: CFrame, angle: number } } = {}
local blinkers: { { part: BasePart, period: number, phase: number, on: boolean, light: Light?, color: Color3 } } = {}

local function scan(inst: Instance)
	local spin = inst:GetAttribute("Spin")
	if type(spin) == "number" and inst:IsA("Model") then
		table.insert(spinners, { model = inst, speed = spin, pivot = inst:GetPivot(), angle = 0 })
	end
	local blink = inst:GetAttribute("Blink")
	if type(blink) == "number" and inst:IsA("BasePart") then
		table.insert(blinkers, {
			part = inst,
			period = blink,
			phase = math.random() * blink,
			on = true,
			light = inst:FindFirstChildWhichIsA("Light"),
			color = inst.Color,
		})
	end
end
for _, d in map:GetDescendants() do
	scan(d)
end
map.DescendantAdded:Connect(scan)

-------------------------------------------------------------------------------- tumbleweeds
local weeds: { { part: BasePart, vel: Vector3, spin: number, hop: number, t: number, life: number, floor: number } } = {}
local folder = Instance.new("Folder")
folder.Name = "Ambience"
folder.Parent = workspace

-- the ground under a weed (it follows dunes; a wall or a building ends it)
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
local function ground(pos: Vector3): number?
	local ex: { Instance } = { folder }
	local dummies = workspace:FindFirstChild("Dummies")
	if dummies then
		table.insert(ex, dummies)
	end
	for _, pl in Players:GetPlayers() do
		if pl.Character then
			table.insert(ex, pl.Character)
		end
	end
	params.FilterDescendantsInstances = ex
	local r = workspace:Raycast(pos + Vector3.new(0, 30, 0), Vector3.new(0, -80, 0), params)
	return if r then r.Position.Y else nil
end

local function newWeed()
	local cam = workspace.CurrentCamera
	local focus = if cam then cam.Focus.Position else Vector3.zero
	local wind = workspace.GlobalWind
	local dir = Vector3.new(wind.X, 0, wind.Z)
	dir = if dir.Magnitude > 0.1 then dir.Unit else Vector3.xAxis
	-- start upwind of where the player is looking, a little to one side
	local side = dir:Cross(Vector3.yAxis)
	local start = focus - dir * 120 + side * (math.random() - 0.5) * 140
	local size = 2.2 + math.random() * 1.6
	local p = Instance.new("Part")
	p.Name = "Tumbleweed"
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(size, size, size)
	p.Color = Color3.fromRGB(150 + math.random(-10, 10), 118, 78)
	p.Material = Enum.Material.Grass
	p.Transparency = 0.15
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = true
	p.CFrame = CFrame.new(Vector3.new(start.X, size / 2, start.Z))
	p.Parent = folder
	table.insert(weeds, { part = p, vel = dir * (12 + math.random() * 8), spin = 0, hop = math.random() * 6, t = 0, life = 22,
		floor = ground(start) or 0 })
end

local nextWeed = os.clock() + 8
local clock = 0
RunService.RenderStepped:Connect(function(dt)
	clock += dt
	for _, s in spinners do
		if s.model.Parent then
			s.angle += s.speed * dt
			s.model:PivotTo(s.pivot * CFrame.Angles(0, s.angle, 0))
		end
	end
	for _, b in blinkers do
		local on = ((clock + b.phase) % b.period) < b.period * 0.45
		if on ~= b.on and b.part.Parent then
			b.on = on
			b.part.Transparency = if on then 0 else 0.55
			b.part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
			if b.light then
				b.light.Enabled = on
			end
		end
	end
	if os.clock() > nextWeed and #weeds < 3 then
		nextWeed = os.clock() + 10 + math.random() * 14
		newWeed()
	end
	for i = #weeds, 1, -1 do
		local w = weeds[i]
		w.t += dt
		if w.t > w.life or not w.part.Parent then
			w.part:Destroy()
			table.remove(weeds, i)
			continue
		end
		-- rolls along, with the odd bounce
		local r = w.part.Size.X / 2
		local pos = w.part.Position + w.vel * dt
		local g = ground(pos)
		if g and g > w.floor + 2.5 then
			-- it has run into something: gone
			w.t = w.life
		elseif g then
			w.floor = g
		end
		w.hop -= dt
		local y = w.floor + r
		if w.hop < 0 then
			local phase = -w.hop
			y = w.floor + r + math.max(0, math.sin(phase * 4) * 1.6)
			if phase > math.pi / 4 then
				w.hop = 1 + math.random() * 5
			end
		end
		local axis = Vector3.yAxis:Cross(w.vel.Unit)
		w.spin += w.vel.Magnitude / r * dt
		w.part.CFrame = CFrame.new(Vector3.new(pos.X, y, pos.Z)) * CFrame.fromAxisAngle(axis, w.spin)
	end
end)

local _ = Players
