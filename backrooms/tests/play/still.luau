-- writes down everything there is to see from a spot, so tests/play/still.py can draw it.
-- PLACE=game.rbxl lune run tests/play/still.luau OUT.json "x z yaw pitch [light] [dark]" ...    yaw in degrees: 0 looks north (-z), 90 west
local process, serde, fs, roblox = require("@lune/process"), require("@lune/serde"), require("@lune/fs"), require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local e = require("./world")(process.env.PLACE or "game.rbxl", { before = function(Roam) Roam.QUIETEST, Roam.QUIET = 900, 901 end })
local RS, server = e.game:GetService("ReplicatedStorage"), e.game:GetService("ServerScriptService").Server
local Light, Power = e.game:GetService("Lighting"), e:require(RS.Shared.Power, "client")
local Spots = e:require(server.Spots, "server")
Spots.may = function() return true end
local function root() return e.unwrap(e.player.Character):FindFirstChild("HumanoidRootPart") end
local names = {}
for k, v in serde.decode("json", fs.readFile("assets/ids.json")) do names["rbxassetid://" .. v] = k end
local function pic(t) local ok, v = pcall(function() return t.TextureContent.Uri end) if ok and v then return v end ok, v = pcall(function() return t.Texture end) return ok and v or "" end
local function comps(c) return { c:GetComponents() } end
local function col(c) return { c.R, c.G, c.B } end
local function size(s) return { s.X, s.Y, s.Z } end
local REACH = tonumber(process.env.FAR or "150")
local function rooms(x, z)
	local out = {}
	for _, p in e.unwrap(e.workspace):GetDescendants() do
		if not p:IsA("BasePart") or p.ClassName == "Terrain" then continue end
		local top = p
		while top.Parent and top.Parent.ClassName ~= "Workspace" do top = top.Parent end
		if top:FindFirstChildOfClass("Humanoid") or top.Name == "You" or top.Name == "Body" then continue end
		local light
		for _, t in p:GetChildren() do if t:IsA("Light") then light = t end end
		local lit = light and (e.store(light).Enabled == nil and light.Enabled or e.store(light).Enabled)
		if p.Transparency >= 1 and not light then
			local any = false
			for _, t in p:GetChildren() do if t.ClassName == "Texture" then any = true end end
			if not any then continue end
		end
		local c = p.CFrame
		local q, h = c:PointToObjectSpace(V.new(x, 4, z)), p.Size / 2
		if V.new(math.max(0, math.abs(q.X) - h.X), math.max(0, math.abs(q.Y) - h.Y), math.max(0, math.abs(q.Z) - h.Z)).Magnitude > REACH then continue end
		local r = { name = p.Name, class = p.ClassName, cf = comps(c), size = size(p.Size), color = col(p.Color), clear = p.Transparency, glow = p.Material.Name == "Neon", tex = {} }
		for _, t in p:GetChildren() do
			if t.ClassName == "Texture" then table.insert(r.tex, { face = t.Face.Name, name = names[pic(t)] or "", u = t.StudsPerTileU, v = t.StudsPerTileV, color = col(t.Color3), clear = t.Transparency, z = t.ZIndex }) end
		end
		local skin = p.Name == "Ceiling" and p:FindFirstChildOfClass("SurfaceAppearance") -- one shape with its picture in it (tools/sheets_shapes.py)
		if skin then table.insert(r.tex, { face = "Bottom", name = "ceiling", u = 14.4, v = 14.4, color = col(skin.Color), clear = 0, z = 0 }) end
		if light and lit then r.light = { kind = light.ClassName, color = col(light.Color), bright = light.Brightness, range = light.Range, face = light.ClassName ~= "PointLight" and light.Face.Name or "", shadows = light.Shadows } end
		table.insert(out, r)
	end
	return out
end
local shots = {}
for n = 2, #process.args do
	local a = process.args[n]:split(" ")
	local x, z, yaw, pitch = tonumber(a[1]), tonumber(a[2]), math.rad(tonumber(a[3])), math.rad(tonumber(a[4] or "0"))
	local dark, torch = table.find(a, "dark") ~= nil, table.find(a, "light") ~= nil
	root().CFrame = CF.new(x, 3, z)
	e.me.yaw, e.me.pitch = yaw, pitch
	for _ = 1, 90 do e:frame(1 / 60) end
	if dark then for i, s in Spots.list do if s.dark == "here" then e:say(RS.Net.Go, i) end end end
	if torch then e:key("F", true) e:key("F", false) end
	for _ = 1, dark and 200 or 30 do e:frame(1 / 60) end
	root().CFrame = CF.new(x, 3, z)
	e.me.yaw, e.me.pitch = yaw, pitch
	for _ = 1, 20 do e:frame(1 / 60) end
	local G = Light:FindFirstChild("Grade")
	table.insert(shots, { cam = comps(e.camera.CFrame), fov = e.camera.FieldOfView, rooms = rooms(x, z), ambient = col(Light.Ambient), fog = col(Light.FogColor), gone = Light.FogEnd, over = Light.ExposureCompensation, contrast = G.Contrast, power = Power.level(x, z) })
	print(string.format("%s: %d parts, ambient %.2f, light %.2f", process.args[n], #shots[#shots].rooms, Light.Ambient.R, shots[#shots].power))
	if dark then for i, s in Spots.list do if s.name == "Yellow rooms" then e:say(RS.Net.Go, i) end end end
	if torch then e:key("F", true) e:key("F", false) end
end
fs.writeFile(process.args[1], serde.encode("json", shots))
print("faults", #(e.faults or {}))
for i, f in e.faults or {} do if i < 6 then print(f) end end
