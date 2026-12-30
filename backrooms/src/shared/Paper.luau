--!strict
-- Puts a picture on a side of something: what colour it is there and, if there are pictures for it, which way every bump faces and how matt it is.
-- A script of the game may not put bumps on anything (Roblox: "lacking capability PluginOrOpenCloud"), it may only copy something that has them.
-- So those come out of the game file: assets/Papers.rbxm, made by tools/papers.py.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Assets = require(script.Parent.Assets) :: any
local Papers = ReplicatedStorage:WaitForChild("Papers")
local function url(id: number): string return "rbxassetid://" .. id end

-- name: as in Assets.  u, v: studs to one picture.  layer: higher ones lie on top
return function(p: BasePart, face: Enum.NormalId, name: string, u: number, v: number, layer: number): Texture
	local bumpy = Papers:FindFirstChild(name)
	local t = (if bumpy then bumpy:Clone() else Instance.new("Texture")) :: Texture
	t.Name = "Texture"
	t.Face = face
	if not bumpy then t.Texture = url(Assets[name]) end
	t.StudsPerTileU, t.StudsPerTileV = u, v
	t.ZIndex = layer
	t.Parent = p
	return t
end
