--!strict
-- Almond Water: a small square bottle here and there, next to some of the rooms with something in them (Scenes).  Drink one and you can run again as if you had never stopped.
-- The server says which are still there, so two people never drink the same one.  An empty place has a bottle again after a few minutes, once nobody is near.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Scenes = require(Shared:WaitForChild("Scenes"))
local Rooms = require(Shared:WaitForChild("Rooms"))
local Place = require(Shared:WaitForChild("Place"))
local Bottles = { all = {} :: { any } }
local REACH = 11 -- studs from it
local AGAIN, FAR = 240, 120 -- seconds until there is one again, once nobody is this near
local GLASS, WATER, PAPER, CAP = Color3.fromRGB(206, 222, 214), Color3.fromRGB(232, 224, 200), Color3.fromRGB(226, 214, 184), Color3.fromRGB(120, 84, 52)

local function part(m: Instance, name: string, size: Vector3, at: CFrame, color: Color3, clear: number): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Transparency = name, size, at, color, clear
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, clear < 0.3
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p:SetAttribute("Clear", clear)
	p.Parent = m
	return p
end
-- there, or drunk
local function show(b: any, on: boolean)
	for _, p in b.model:GetChildren() do
		p.Transparency = on and p:GetAttribute("Clear") or 1
		local g = p:FindFirstChildOfClass("SurfaceGui")
		if g then g.Enabled = on end
	end
	b.prompt.Enabled = on
end
-- drunk: this one has been drunk by this player
function Bottles.build(parent: Instance, may: (Player, any) -> boolean, drunk: (Player) -> ())
	for px = 0, Rooms.pieces - 1 do for pz = 0, Rooms.pieces - 1 do Rooms.at(px, pz) end end
	for _, s in Scenes.at do
		if not s.bottle then continue end
		local m = Instance.new("Model")
		m.Name = "Bottle"
		local at = CFrame.new(s.bottle[1], s.bottle[2], s.bottle[3]) * CFrame.Angles(0, s.bottle[4], 0)
		local body = part(m, "Glass", Vector3.new(0.46, 0.82, 0.46), at * CFrame.new(0, 0.41, 0), GLASS, 0.55)
		part(m, "Water", Vector3.new(0.38, 0.62, 0.38), at * CFrame.new(0, 0.35, 0), WATER, 0)
		part(m, "Neck", Vector3.new(0.2, 0.16, 0.2), at * CFrame.new(0, 0.9, 0), GLASS, 0.4)
		part(m, "Cap", Vector3.new(0.25, 0.12, 0.25), at * CFrame.new(0, 1.02, 0), CAP, 0)
		local label = part(m, "Label", Vector3.new(0.48, 0.36, 0.48), at * CFrame.new(0, 0.38, 0), PAPER, 0)
		for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
			local g = Instance.new("SurfaceGui")
			g.Face, g.SizingMode, g.PixelsPerStud, g.LightInfluence, g.MaxDistance = side, Enum.SurfaceGuiSizingMode.PixelsPerStud, 220, 1, 30
			local t = Instance.new("TextLabel")
			t.BackgroundTransparency, t.Size = 1, UDim2.fromScale(1, 1)
			t.Font, t.TextSize, t.TextColor3 = Enum.Font.Garamond, 27, Color3.fromRGB(74, 50, 30)
			t.Text, t.TextWrapped = "Almond\nWater", true
			t.Parent = g
			g.Parent = label
		end
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText, prompt.ObjectText = "Drink", ""
		prompt.HoldDuration, prompt.MaxActivationDistance, prompt.RequiresLineOfSight = 0, 8, false
		prompt.Parent = body
		m.Parent = parent
		local b = { x = s.bottle[1], y = s.bottle[2], z = s.bottle[3], stand = nil :: any, model = m, prompt = prompt, gone = nil :: number? }
		table.insert(Bottles.all, b)
		prompt.Triggered:Connect(function(player: Player)
			if b.gone or not may(player, b) then return end
			b.gone = workspace:GetServerTimeNow()
			show(b, false)
			drunk(player)
		end)
	end
end
-- where somebody stands who drinks it, and which way they look.  nil: nobody gets near enough
function Bottles.stand(b: any): (number?, number, number, number)
	if b.stand == nil then
		b.stand = false
		for _, far in { 3, 4, 5, 6.5 } do
			for i = 0, 11 do
				local a = i * math.pi / 6
				local x, z = b.x + math.sin(a) * far, b.z + math.cos(a) * far
				if not b.stand and Place.clear(x, z, x, z, Place.girth) and Place.clear(x, z, b.x, b.z) then b.stand = { x, z, math.atan2(x - b.x, z - b.z), math.atan2(b.y - 4, far) } end
			end
		end
	end
	local s = b.stand
	if not s then return nil, 0, 0, 0 end
	return s[1], s[2], s[3], s[4]
end
-- the Familiar drinks it
function Bottles.take(b: any, now: number): boolean
	if b.gone then return false end
	b.gone = now
	show(b, false)
	return true
end
function Bottles.near(b: any, x: number, z: number): boolean return (b.x - x) ^ 2 + (b.z - z) ^ 2 < REACH * REACH and Place.clear(x, z, b.x, b.z) end
local look = 0
function Bottles.step(now: number, people: { any })
	if now < look then return end
	look = now + 4
	for _, b in Bottles.all do
		if not b.gone or now - b.gone < AGAIN then continue end
		local near = false
		for _, p in people do if (p.x - b.x) ^ 2 + (p.z - b.z) ^ 2 < FAR * FAR then near = true break end end
		if not near then
			b.gone = nil
			show(b, true)
		end
	end
end
return Bottles
