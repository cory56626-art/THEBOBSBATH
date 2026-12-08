-- Dressing the level at start-up: the newer Roblox materials (carpet, plaster, cardboard) can't be written into
-- the place file, so parts are tagged and switched here; the EXIT sign gets its lettering.
local CollectionService = game:GetService("CollectionService")

local MATERIALS = { MatCarpet = "Carpet", MatPlaster = "Plaster", MatCardboard = "Cardboard" }
for tag, name in MATERIALS do
	local ok, mat = pcall(function()
		return (Enum.Material :: any)[name]
	end)
	if ok and mat then
		for _, p in CollectionService:GetTagged(tag) do
			if p:IsA("BasePart") then
				p.Material = mat
			end
		end
	end
end

local level = workspace:WaitForChild("Level")
local places = level:WaitForChild("Places")
local exit = places:FindFirstChild("exit_sign")
local sign = exit and exit:FindFirstChild("ExitSign", true)
if sign and sign:IsA("BasePart") then
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local g = Instance.new("SurfaceGui")
		g.Face = face
		g.LightInfluence = 0
		g.Brightness = 2
		g.CanvasSize = Vector2.new(200, 80)
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.fromScale(1, 1)
		t.Font = Enum.Font.GothamBlack
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(255, 70, 50)
		t.Text = "EXIT"
		t.Parent = g
		g.Parent = sign
	end
end
