-- opens the game with both halves running, a body for the player, sounds that keep time, and the camera Roblox would give you
local Engine, roblox = require("./engine"), require("@lune/roblox")
local V, CF = roblox.Vector3, roblox.CFrame
return function(place, opt)
	opt = opt or {}
	local e = Engine.open(place, { quiet = false, name = "Tester", uis = opt.uis })
	local game_ = e.game
	local LEN = { run = 6.379521, walk = 6.846396, prowl = 10.1275, slam = 8.101896, tread = 8.557708, scream = 9.147521, kill = 3.85, drag = 2.4, stomp = 0.5, drop = 0.55, hum = 8, steps = 4 }
	local function store(i) return e.store(i) end
	local function x(i) local s = store(i) if not s.snd then s.snd = { on = false, at = 0, t0 = 0, v = 1 } end return s.snd end
	local byId = {}
	for k, v in require("@lune/serde").decode("json", require("@lune/fs").readFile("assets/ids.json")) do byId["rbxassetid://" .. v] = k end
	local function len(i) return LEN[byId[i.SoundId] or ""] or 0 end
	local function pos(i) local s = x(i) if not s.on then return s.at end local p = s.at + (e.now - s.t0) * s.v if i.Looped then return p % len(i) end if p >= len(i) then s.on = false s.at = 0 return 0 end return p end
	e.METHODS.Sound = {
		Play = function(p) local i = e.unwrap(p) local s = x(i) s.on, s.at, s.t0 = true, 0, e.now if e.heard then e.heard(byId[i.SoundId], i) end end,
		Stop = function(p) local s = x(e.unwrap(p)) s.on, s.at = false, 0 end,
	}
	e.GET.Sound = { IsPlaying = function(i) pos(i) return x(i).on end, TimePosition = pos, TimeLength = len, PlaybackSpeed = function(i) return x(i).v end }
	e.SET.Sound = { TimePosition = function(i, v) local s = x(i) s.at, s.t0 = v, e.now end, PlaybackSpeed = function(i, v) local s = x(i) s.at, s.t0 = pos(i), e.now s.v = v end }
	e.SET.RemoteFunction = { OnServerInvoke = function(i, f) store(i).f = f end }
	e.METHODS.RemoteFunction = { InvokeServer = function(p, ...) e:wait(0.06) local was = e.cx e.cx = "server" local r = table.pack(store(e.unwrap(p)).f(e.player, ...)) e.cx = was e:wait(0.03) return table.unpack(r, 1, r.n) end }
	local function character(player)
		local m = roblox.Instance.new("Model") m.Name = "Tester"
		local function part(n, s, at) local p = roblox.Instance.new("Part") p.Name = n p.Size = s p.CFrame = CF.new(at) p.Parent = m return p end
		local root = part("HumanoidRootPart", V.new(2, 2, 1), V.new(0, 3, 0)) root.Transparency = 1 root.CanCollide = false
		-- the sizes and joints of a real avatar (R15)
		local at = { HumanoidRootPart = root }
		local function on(name, size, parent, joint, x, y, z, below)
			local j = parent.CFrame.Position + V.new(x, y, z)
			local p = part(name, size, j + V.new(0, below, 0))
			at[name] = p
			for _, q in { parent, p } do local a = roblox.Instance.new("Attachment") a.Name = joint .. "RigAttachment" a.CFrame = CF.new(j - q.CFrame.Position) a.Parent = q end
			return p
		end
		local low = on("LowerTorso", V.new(1.99, .4, 1), root, "Root", 0, -1, 0, .2)
		local top = on("UpperTorso", V.new(1.94, 1.7, 1), low, "Waist", 0, .2, 0, .8)
		on("Head", V.new(1.16, 1.18, 1.16), top, "Neck", 0, .8, 0, .55)
		for _, s in { -1, 1 } do
			local n = s == 1 and "Right" or "Left"
			local a = on(n .. "UpperArm", V.new(.8, 1.24, .8), top, n .. "Shoulder", 1 * s, .56, 0, -.4)
			local b = on(n .. "LowerArm", V.new(.76, 1.12, .76), a, n .. "Elbow", .3 * s, -.33, 0, -.26)
			on(n .. "Hand", V.new(.7, .32, .7), b, n .. "Wrist", 0, -.5, 0, -.15)
			local c = on(n .. "UpperLeg", V.new(.92, 1.36, .92), low, n .. "Hip", .5 * s, -.2, 0, -.42)
			local d = on(n .. "LowerLeg", V.new(.88, 1.3, .88), c, n .. "Knee", 0, -.4, 0, -.38)
			on(n .. "Foot", V.new(.9, .31, 1), d, n .. "Ankle", 0, -.55, 0, -.1)
		end
		m.PrimaryPart = root
		local h = roblox.Instance.new("Humanoid") h.HipHeight = 2 h.CameraOffset = V.new(0, 0, 0) h.WalkSpeed = 12 h.Parent = m
		m.Parent = e.workspace
		player.Character = e.wrap(m)
	end
	e.METHODS.Player.LoadCharacterAsync = function(p) e:wait(0.4) local old = p.Character if old then old:Destroy() end character(p) end
	e.METHODS.Player.LoadCharacter = e.METHODS.Player.LoadCharacterAsync
	-- the other parts of a body follow its root
	local offs = {}
	e.GET.Humanoid.HipHeight = function() return 2 end
	local me = { yaw = 0, pitch = 0, move = nil }
	e.me = me
	e.bound.RobloxCamera = { p = 200, f = function()
		local cam = e.camera
		if tostring(cam.CameraType):find("Scriptable") then return end
		local c = e.player.Character
		local root, h = c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
		if not root then return end
		local eye = root.CFrame.Position + V.new(0, 1.5 + (root.Size.Y - 2) / 2, 0) + h.CameraOffset
		cam.CFrame = CF.new(eye) * CF.Angles(0, me.yaw, 0) * CF.Angles(me.pitch, 0, 0)
	end }
	e.bound.Body = { p = 100, f = function()
		local c = e.player.Character
		local root = c and e.unwrap(c):FindFirstChild("HumanoidRootPart")
		if not root then return end
		local hum = c:FindFirstChildOfClass("Humanoid")
		hum:Move(me.move or V.new(0, 0, 0))
		if not offs[root] then offs[root] = {} for _, p in root.Parent:GetChildren() do if p:IsA("BasePart") and p ~= root then offs[root][p] = root.CFrame:Inverse() * p.CFrame end end end
		if not root.Anchored then root.CFrame = CF.new(root.CFrame.Position) * CF.Angles(0, me.yaw, 0) end
		for p, o in offs[root] do p.CFrame = root.CFrame * o end
	end }
	local ss = game_:GetService("ServerScriptService")
	e:start(ss.Server.Main, "server")
	e:join()
	for _ = 1, 40 do e:frame(1 / 60) end
	e.client = game_:GetService("StarterPlayer").StarterPlayerScripts.Client
	e:start(e.client.Main, "client")
	return e
end
