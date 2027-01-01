--!strict
-- The doors on your screen (Doors): they swing, they fall shut, and they fly to pieces when he comes through.  A button at the knob opens and shuts them, and
-- if you run at one you push it open with your shoulder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Doors = require(Shared:WaitForChild("Doors"))
local Ask = require(script.Parent:WaitForChild("Ask"))
local Bodies = ReplicatedStorage:WaitForChild("Bodies"):WaitForChild("Doors")
local Hinges = {}
local WIDE = math.rad(104) -- how far one opens
local SWING, FALL = 0.5, 0.34 -- seconds to open and to shut
local HUNG = CFrame.new(-Doors.WIDE / 2, 0, 0) -- where the hinges are
local DOWN = 78 -- studs a second, every second: how things fall here

type Bit = { part: BasePart, at: Vector3, v: Vector3, turn: Vector3, spin: number, rest: CFrame, lands: number }
type Hung = { d: any, model: Model, leaf: BasePart?, brass: BasePart?, block: BasePart, prompt: ProximityPrompt, base: CFrame, way: number, angle: number, from: number, to: number, since: number, long: number, bits: { Bit }?, tug: number? }
local up: { [number]: Hung } = {} -- the ones around you
local moving: { [number]: Hung } = {}
local send: (number) -> () = function() end
local asked = 0
local known: { [number]: boolean } = {} -- the locked ones you have tried
local TUG = 0.7 -- seconds somebody pulls at one
Hinges.heard = function(_kind: string, _at: BasePart) end -- a door has made a sound (client Creaks)

local function shape(name: string): BasePart
	local p = (Bodies:WaitForChild(name) :: BasePart):Clone()
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	return p
end
-- the wood has its own colour, but somebody may have painted it
local function paint(d: any, p: BasePart)
	local skin = d.tint and p:FindFirstChildOfClass("SurfaceAppearance")
	if skin then skin.Color = Color3.fromRGB(d.tint[1], d.tint[2], d.tint[3]) end
end
local function plain(name: string, size: Vector3, at: CFrame): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Anchored = name, size, at, true
	p.CanTouch, p.CanQuery = false, false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return p
end
local function pose(h: Hung)
	local at = h.base * HUNG * CFrame.Angles(0, h.angle * h.way, 0) * HUNG:Inverse()
	if h.leaf then h.leaf:PivotTo(at) end
	if h.brass then h.brass:PivotTo(at) end
end
local function aim(d: any, state: number): number return math.abs(state) == Doors.OPEN and state * (d.wide and math.rad(d.wide) or WIDE) or 0 end
local function label(h: Hung)
	local s = h.d.state
	h.prompt.Enabled = math.abs(s) ~= Doors.GONE
	h.prompt.ActionText = known[h.d.door] and "Locked" or s == Doors.SHUT and "Open" or "Close"
end

local function whole(h: Hung)
	local leaf, brass = shape("Leaf"), shape("Brass")
	h.leaf, h.brass = leaf, brass
	paint(h.d, leaf)
	pose(h)
	leaf.Parent, brass.Parent = h.model, h.model
end
-- what is left of it.  way: 1 or -1, the side he went to.  now: nil if it happened before you came
local function wreck(h: Hung, way: number, now: number?)
	local d = h.d
	for _, p in { h.leaf, h.brass } do if p then (p :: BasePart):Destroy() end end
	h.leaf, h.brass = nil, nil
	local stump = shape("Stump")
	paint(d, stump)
	stump:PivotTo(h.base * HUNG * CFrame.Angles(0, h.way * way * math.rad(17), 0) * HUNG:Inverse())
	stump.Parent = h.model
	local cx, cz, nx, nz = Doors.at(d)
	local r = Random.new(d.door) -- the same mess on every screen
	local bits = {}
	for i = 1, 11 do
		local p = shape("Splinter" .. ((i - 1) % 5 + 1))
		local side, high = r:NextNumber(-1.4, 1.4), r:NextNumber(0.6, 7.6)
		local at = Vector3.new(cx + side * nz, high, cz + side * nx)
		local out, off = r:NextNumber(7, 24) * way, r:NextNumber(-6, 6)
		local v = Vector3.new(nx * out + nz * off, r:NextNumber(0, 9), nz * out + nx * off)
		-- it lands flat, where the throw takes it
		local lands = (v.Y + math.sqrt(v.Y * v.Y + 2 * DOWN * high)) / DOWN
		local rest = CFrame.new(at.X + v.X * lands, 0.075 + 0.002 * i, at.Z + v.Z * lands) * CFrame.Angles(0, r:NextNumber(-3, 3), 0) * CFrame.Angles(math.rad(90), 0, 0)
		local axis = Vector3.new(r:NextNumber(-1, 1), r:NextNumber(-1, 1), r:NextNumber(-1, 1))
		local b: Bit = { part = p, at = at, v = v, turn = axis.Magnitude > 0.1 and axis.Unit or Vector3.xAxis, spin = r:NextNumber(5, 14), rest = rest, lands = lands }
		paint(d, p)
		p.CFrame = now and CFrame.new(at) or rest
		p.Parent = h.model
		table.insert(bits, b)
	end
	if now then
		h.bits, h.since = bits, now
		moving[d.door] = h
	end
end

-- puts one up (Halls)
function Hinges.hang(d: any): Model
	local cx, cz, nx, nz = Doors.at(d)
	local m = Instance.new("Model")
	m.Name = "Door"
	local plane = CFrame.new(cx, 0, cz) * CFrame.Angles(0, d.flat and 0 or math.rad(90), 0)
	local base = plane * CFrame.Angles(0, d.hinge < 0 and math.pi or 0, 0)
	local frame = shape("Frame")
	frame:PivotTo(plane)
	frame.Parent = m
	local flat = d.flat
	local block = plain("Block", Vector3.new(flat and Doors.WIDE or 0.5, Doors.HIGH, flat and 0.5 or Doors.WIDE), CFrame.new(cx, Doors.HIGH / 2, cz))
	block.Transparency, block.CastShadow = 1, false
	block.CanCollide = d.state == Doors.SHUT
	block.Parent = m
	local knob = Instance.new("Attachment")
	knob.Name, knob.Position = "Knob", Vector3.new(0, 3.9 - Doors.HIGH / 2, 0)
	knob.Parent = block
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText, prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = "", 0, 6.5, false
	prompt.Parent = knob
	-- from your side of it: a shut door stops every look, and so does the wall it is in
	Ask.add(prompt, function(x: number, z: number): (number, number)
		local side = Doors.side(d, x, z)
		return cx + nx * side * 0.9, cz + nz * side * 0.9
	end)
	-- turned this way it opens to +x or +z
	local tip = base.LookVector
	local h: Hung = { d = d, model = m, leaf = nil, brass = nil, block = block, prompt = prompt, base = base, way = tip.X * nx + tip.Z * nz > 0 and 1 or -1, angle = aim(d, d.state), from = 0, to = 0, since = 0, long = 1, bits = nil }
	h.to = h.angle
	if math.abs(d.state) == Doors.GONE then wreck(h, d.state > 0 and 1 or -1)
	else whole(h) end
	label(h)
	prompt.Triggered:Connect(function() Hinges.ask(d) end)
	up[d.door] = h
	m.Destroying:Connect(function()
		if up[d.door] == h then up[d.door], moving[d.door] = nil, nil end
	end)
	return m
end

-- it has a new state.  quiet: no sound (you weren't there, or your screen had it wrong)
function Hinges.change(id: number, state: number, quiet: boolean?)
	local d = Doors.get(id)
	if not d or d.state == state then return end
	local was = d.state
	Doors.set(id, state)
	local h = up[id]
	if not h then return end
	label(h)
	local now = os.clock()
	if math.abs(state) == Doors.GONE then
		h.block.CanCollide = false
		wreck(h, state > 0 and 1 or -1, now)
		if not quiet then Hinges.heard("smash", h.block) end
		return
	end
	if math.abs(was) == Doors.GONE then
		-- a new one.  Nobody is near enough to see it come (Keeper)
		for _, p in h.model:GetChildren() do if p.Name == "Stump" or p.Name:find("^Splinter") then p:Destroy() end end
		h.bits, moving[id] = nil, nil
		h.angle = aim(d, state)
		h.to = h.angle
		h.block.CanCollide = state == Doors.SHUT
		whole(h)
		return
	end
	h.from, h.to, h.since, h.long = h.angle, aim(d, state), now, state == Doors.SHUT and FALL or SWING
	if state ~= Doors.SHUT then h.block.CanCollide = false end
	moving[id] = h
	if not quiet then Hinges.heard(state == Doors.SHUT and "shut" or "open", h.block) end
end
-- somebody pulls at a locked one: it gives a little, and that is all
function Hinges.rattle(id: number)
	local d = Doors.get(id)
	local h = up[id]
	if not d or not h or not d.lock then return end
	h.tug = os.clock()
	moving[id] = h
	Hinges.heard("locked", h.block)
end
-- you want this one open or shut.  Your own screen doesn't wait for the server
function Hinges.ask(d: any)
	local now = os.clock()
	if now - asked < 0.3 or math.abs(d.state) == Doors.GONE then return end
	if d.lock then
		asked = now + 0.35
		send(d.door)
		known[d.door] = true
		local h = up[d.door]
		if h then label(h) end
		Hinges.rattle(d.door)
		return
	end
	asked = now
	send(d.door)
	local p = workspace.CurrentCamera.CFrame.Position
	Hinges.change(d.door, d.state == Doors.SHUT and Doors.OPEN * -Doors.side(d, p.X, p.Z) or Doors.SHUT)
end
function Hinges.load(tell: (number) -> ()) send = tell end

-- once a frame.  x, z: where you are; vx, vz: where you push to; run: you are running
function Hinges.step(x: number, z: number, vx: number, vz: number, run: boolean)
	local now = os.clock()
	for id, h in moving do
		local bits = h.bits
		if bits then
			local t, still = now - h.since, true
			for _, b in bits do
				if t < b.lands then
					still = false
					local at = CFrame.new(b.at + b.v * t - Vector3.new(0, DOWN / 2 * t * t, 0)) * CFrame.fromAxisAngle(b.turn, b.spin * t)
					-- the last bit of the fall it turns flat
					local k = math.clamp(1 - (b.lands - t) / 0.12, 0, 1)
					b.part.CFrame = at.Rotation:Lerp(b.rest.Rotation, k) + at.Position
				elseif b.part.CFrame ~= b.rest then
					b.part.CFrame = b.rest
				end
			end
			if still then h.bits, moving[id] = nil, nil end
			continue
		end
		if h.tug then
			local t = now - h.tug
			local on = t < TUG
			-- against the frame and back, three times, and less each time
			h.angle = on and math.max(0, math.sin(t * 2 * math.pi / 0.15)) * 0.011 * (1 - t / TUG) * (t > 0.14 and 1 or 0) or 0
			pose(h)
			if not on then h.tug, moving[id] = nil, nil end
			continue
		end
		local u = math.clamp((now - h.since) / h.long, 0, 1)
		-- open: a push, and it runs out.  Shut: faster and faster
		local k = h.to == 0 and u * u * (1.6 - 0.6 * u) or 1 - (1 - u) ^ 2.4
		h.angle = h.from + (h.to - h.from) * k
		pose(h)
		if u >= 1 then
			local d = h.d
			-- solid again as soon as you are out of it
			if d.state == Doors.SHUT then
				if x > d[1] - 1.1 and x < d[3] + 1.1 and z > d[2] - 1.1 and z < d[4] + 1.1 then continue end
				h.block.CanCollide = true
			end
			moving[id] = nil
		end
	end
	if not run then return end
	local v = math.sqrt(vx * vx + vz * vz)
	if v < 0.1 then return end
	for _, h in up do
		local d = h.d
		if d.state ~= Doors.SHUT or known[d.door] then continue end
		local cx, cz, nx, nz = Doors.at(d)
		local dx, dz = cx - x, cz - z
		local ahead, off = math.abs(dx * nx + dz * nz), math.abs(dx * nz + dz * nx)
		if ahead < 3.4 and off < 2 and (dx * vx + dz * vz) * (ahead > 0.3 and 1 or 0) > 0 and math.abs(vx * nx + vz * nz) / v > 0.6 then
			Hinges.ask(d)
			return
		end
	end
end
Hinges.up, Hinges.moving = up, moving
return Hinges
