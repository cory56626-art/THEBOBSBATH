-- plays a round with the Still Life and writes down everything the camera saw, so tools outside the game can make a clip of it.
-- PLACE=game.rbxl lune run tests/play/figure_film.luau OUT.json [FPS] : down the long hall of the office, zoomed in, and then he comes
local process, serde, fs, roblox = require("@lune/process"), require("@lune/serde"), require("@lune/fs"), require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
local e = require("./world")(process.env.PLACE or "game.rbxl", { before = function(Roam) Roam.QUIETEST, Roam.QUIET = 900, 901 end })
local RS, server = e.game:GetService("ReplicatedStorage"), e.game:GetService("ServerScriptService").Server
local Light = e.game:GetService("Lighting")
local Spots, Server, Place = e:require(server.Spots, "server"), e:require(server.Still, "server"), e:require(RS.Shared.Place, "client")
local Still, Zoom, Howl, Grip = e:require(e.client.Still, "client"), e:require(e.client.Zoom, "client"), e:require(e.client.Howl, "client"), e:require(RS.Shared.Grip, "client")
Spots.may = function() return true end
local FPS = tonumber(process.args[2] or "30")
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
		if top:FindFirstChildOfClass("Humanoid") or top.Name == "You" or top.Name == "Body" or top.Name == "Still" or top.Name == "Remainder" or top.Name == "Blood" then continue end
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
local X, Z0, Z1 = 1402, 24, 148
while not Place.clear(X, Z0, X, Z0, 2.2) or not Place.clear(X, Z0, X, Z1, 1) do Z0 += 1 end
Server.show = function(self, now) self.x, self.z, self.yaw, self.dir, self.speed = X, Z0, math.pi, math.pi, 0 self.till, self.calm = now + 90, now self:enter("stand", now, "film") return X, Z1, 0 end
for _ = 1, 200 do e:frame(1 / 60) end
for i, s in Spots.list do if s.name == "Still Life, far away" then RS.Net.Go:FireServer(i) end end
for _ = 1, 150 do e:frame(1 / 60) end
e.me.yaw, e.me.pitch = 0, 0.01
for _ = 1, 30 do e:frame(1 / 60) end
local static = rooms(X, Z1 - 20)
local st = Still.state()
local steps, land, t0 = {}, Howl.land, e.now
Howl.land = function(v) table.insert(steps, { e.now - t0, v }) return land(v) end
local frames, caught, every = {}, nil, math.floor(60 / FPS + 0.5)
for i = 0, 60 * 30 do
	if i == 60 then Zoom.set(true) end
	if Still.mode == "run" and Still.far < 62 and Still.far > 60 then Zoom.set(false) end
	e:frame(1 / 60)
	local held = e.camera.CameraType == roblox.Enum.CameraType.Scriptable
	if held and not caught then caught = e.now - t0 end
	if i % every == 0 then
		local f = { t = e.now - t0, cam = comps(e.camera.CFrame), fov = e.camera.FieldOfView, root = comps(st.root.CFrame), bones = {}, far = Still.far, scream = Howl.state().shout, blood = {} }
		for k, b in st.bones do f.bones[k] = comps(b.Transform) end
		for _, m in e.workspace:GetChildren() do if m.Name == "Blood" then for _, p in m:GetChildren() do if p.Transparency < 1 then table.insert(f.blood, { comps(p.CFrame), size(p.Size) }) end end end end
		table.insert(frames, f)
	end
	if caught and e.now - t0 - caught > Grip.OFF then break end
end
fs.writeFile(process.args[1], serde.encode("json", { fps = 60 / every, caught = caught, steps = steps, frames = frames, rooms = static, ambient = col(Light.Ambient), over = Light.ExposureCompensation }))
print(#frames, "frames,", #static, "parts, caught after", caught, "he stood", Z1 - Z0, "studs away,", #steps, "steps")
