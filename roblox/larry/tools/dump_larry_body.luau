-- (appended after the LarryRig source by tools/preview_larry.py) pose Larry ten ways and dump every part
local HttpService = game:GetService("HttpService")
local folder = Instance.new("Folder")
folder.Parent = workspace
local poses = {
	{ "stand", {} },
	{ "walk", { walk = 1, phase = 0.9 } },
	{ "sit", { sit = 1, tailUp = 0 } },
	{ "loaf", { loaf = 1, tailUp = 0 } },
	{ "sleep", { loaf = 1, tailUp = 0, eyesOpen = 0, headDown = 0.35 } },
	{ "eat", { headDown = 1, tailUp = 0.8 } },
	{ "hiss", { arch = 1, earsBack = 1, mouth = 1, tailPuff = 1, slit = 1 } },
	{ "paw", { sit = 1, paw = 1, tailUp = 0, headRoll = 0.25 } },
	{ "squish", { squish = 0.35, collar = 1 } },
	{ "creepy", { sit = 1, glow = 1, slit = 1, headYaw = 0.6, tailUp = 0, collar = 2 } },
}
local out = {}
for i, pz in poses do
	local rig = Rig.build(folder)
	local st = Rig.defaultState()
	st.t = 1.3
	for k, v in pz[2] do
		st[k] = v
	end
	local root = CFrame.new((i - 1) * 7 - 31, 0, 0) * CFrame.Angles(0, 2.5, 0)
	local cfs = Rig.pose(rig, root, st)
	for part, cf in cfs do
		local c = { cf:GetComponents() }
		local col = part.Color
		table.insert(out, { pose = pz[1], name = part.Name, kind = part:GetAttribute("Kind"), cf = c,
			size = { part.Size.X, part.Size.Y, part.Size.Z },
			color = { math.floor(col.R * 255), math.floor(col.G * 255), math.floor(col.B * 255) },
			material = part.Material.Name, transparency = part.Transparency })
	end
end
return HttpService:JSONEncode(out)
