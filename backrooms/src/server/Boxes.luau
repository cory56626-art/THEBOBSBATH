--!strict
-- The breaker boxes on the walls, one for every piece that has electricity (Power.box).  While it is off a red light burns on its box, and on the floor and the walls round it: that is what you look for in the dark.
-- Hold the button for three seconds and the lever goes up, with a clunk you hear a few rooms away.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Power = require(Shared:WaitForChild("Power"))
local Rooms = require(Shared:WaitForChild("Rooms"))
local Boxes = {}
type One = { on: boolean, lever: BasePart, up: CFrame, down: CFrame, eye: BasePart, glow: PointLight, prompt: ProximityPrompt, clunk: { Sound } }
-- what the lever sounds like ("breaker_2", picked by the owner of the game), out of the sound library Roblox gives every game: a big breaker, the steel box round it, and the power coming on.
-- recording, from, to (seconds), how fast, how loud, seconds after the beginning
local CLUNK: { { number } } = { { 9113808218, 0, 1, 0.62, 1.62, 0 }, { 9125660253, 0.64, 1.25, 0.9, 1, 0.01 }, { 9117885418, 0.9, 1.6, 0.75, 0.6, 0.4 } }
local all: { [number]: One } = {}
local HIGH = 4.7 -- the middle of it, over the floor

local function part(parent: Instance, name: string, size: Vector3, at: CFrame, color: Color3, material: Enum.Material): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, at, color, material
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end
-- thrown: somebody has held the button long enough at the box of piece k
function Boxes.build(parent: Instance, thrown: (Player, number) -> ())
	for k = 1, Power.count do
		local b = Power.box(k)
		if not b then continue end
		local m = Instance.new("Model")
		m.Name = "Breaker"
		local at = CFrame.lookAlong(Vector3.new(b.x, HIGH, b.z), Vector3.new(b.nx, 0, b.nz)) -- -z is away from the wall
		local STEEL, metal = Color3.fromRGB(104, 109, 101), Enum.Material.Metal
		local case = part(m, "Case", Vector3.new(1.15, 1.8, 0.34), at * CFrame.new(0, 0, -0.17), STEEL, metal)
		part(m, "Lid", Vector3.new(0.98, 1.6, 0.05), at * CFrame.new(0, 0, -0.36), Color3.fromRGB(122, 127, 117), metal)
		part(m, "Hinge", Vector3.new(0.05, 1.3, 0.07), at * CFrame.new(0.5, 0, -0.37), Color3.fromRGB(74, 78, 72), metal)
		part(m, "Slot", Vector3.new(0.2, 0.86, 0.03), at * CFrame.new(-0.12, -0.05, -0.39), Color3.fromRGB(24, 24, 23), Enum.Material.SmoothPlastic)
		part(m, "Sign", Vector3.new(0.3, 0.22, 0.02), at * CFrame.new(0.24, 0.52, -0.39), Color3.fromRGB(196, 160, 44), Enum.Material.SmoothPlastic)
		-- the pipe with the cables, up through the ceiling
		local long = Rooms.height - HIGH - 0.9
		local pipe = part(m, "Pipe", Vector3.new(long, 0.24, 0.24), at * CFrame.new(0.2, 0.9 + long / 2, -0.14) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(128, 131, 124), metal)
		pipe.Shape = Enum.PartType.Cylinder
		local pivot = at * CFrame.new(-0.12, -0.05, -0.4)
		local up, down = pivot * CFrame.Angles(math.rad(38), 0, 0) * CFrame.new(0, 0, -0.26), pivot * CFrame.Angles(math.rad(-38), 0, 0) * CFrame.new(0, 0, -0.26)
		local lever = part(m, "Lever", Vector3.new(0.13, 0.13, 0.52), up, Color3.fromRGB(118, 34, 28), Enum.Material.SmoothPlastic)
		local eye = part(m, "Eye", Vector3.new(0.2, 0.2, 0.2), at * CFrame.new(-0.36, 0.62, -0.39), Color3.fromRGB(34, 62, 36), Enum.Material.SmoothPlastic)
		eye.Shape = Enum.PartType.Ball
		local glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Brightness, glow.Shadows, glow.Enabled = Color3.fromRGB(255, 38, 22), 15, 1.7, false, false
		glow.Parent = eye
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText = "Power back on", ""
		prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight, prompt.Enabled = 3, 9, false, false
		prompt.Parent = case
		local clunk: { Sound } = {}
		for i, c in CLUNK do
			local s = Instance.new("Sound")
			local id = c[1]
			s.Name, s.SoundId = "Clunk", "rbxassetid://" .. id
			s.PlaybackRegionsEnabled, s.PlaybackRegion = true, NumberRange.new(c[2], c[3])
			s.PlaybackSpeed, s.Volume = c[4], c[5]
			s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 9, 170
			s.Parent = case
			clunk[i] = s
		end
		prompt.Triggered:Connect(function(player: Player) thrown(player, k) end)
		m.Parent = parent
		all[k] = { on = true, lever = lever, up = up, down = down, eye = eye, glow = glow, prompt = prompt, clunk = clunk }
	end
end
-- a switch somewhere has been thrown, or has tripped
function Boxes.show()
	for k, b in all do
		local on = not Power.out(k)
		if on == b.on then continue end
		b.on = on
		b.lever.CFrame = on and b.up or b.down
		b.eye.Color, b.eye.Material = on and Color3.fromRGB(34, 62, 36) or Color3.fromRGB(255, 44, 28), on and Enum.Material.SmoothPlastic or Enum.Material.Neon
		b.glow.Enabled, b.prompt.Enabled = not on, not on
		for i, s in b.clunk do task.delay(CLUNK[i][6], function() s:Play() end) end
	end
end
return Boxes
