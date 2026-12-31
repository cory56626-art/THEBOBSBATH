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
	-- the sizes and joints of a real avatar (R6)
	local LIMBS = { ["Left Arm"] = { V.new(-1.5, .5, 0), 1 }, ["Right Arm"] = { V.new(1.5, .5, 0), -1 }, ["Left Leg"] = { V.new(-.5, -1, 0), -1 }, ["Right Leg"] = { V.new(.5, -1, 0), 1 } }
	local function character(name)
		local m = roblox.Instance.new("Model") m.Name = name
		local function part(n, s, at) local p = roblox.Instance.new("Part") p.Name = n p.Size = s p.CFrame = CF.new(at + V.new(0, 3, 0)) p.Parent = m return p end
		local root = part("HumanoidRootPart", V.new(2, 2, 1), V.new(0, 0, 0)) root.Transparency = 1 root.CanCollide = false
		local head, chest = part("Head", V.new(2, 1, 1), V.new(0, 1.5, 0)), part("Torso", V.new(2, 2, 1), V.new(0, 0, 0))
		for n, l in LIMBS do part(n, V.new(1, 2, 1), l[1] - V.new(0, n:find("Arm") and .5 or 1, 0)) end
		for _, a in { { head, "HatAttachment", V.new(0, .6, 0) }, { chest, "BodyBackAttachment", V.new(0, 0, .5) } } do local q = roblox.Instance.new("Attachment") q.Name = a[2] q.CFrame = CF.new(a[3]) q.Parent = a[1] end
		m.PrimaryPart = root
		local h = roblox.Instance.new("Humanoid") h.RigType = roblox.Enum.HumanoidRigType.R6 h.HipHeight = 0 h.CameraOffset = V.new(0, 0, 0) h.WalkSpeed = 12 h.Parent = m
		return m
	end
	e.METHODS.Players.GetHumanoidDescriptionFromUserIdAsync = function() e:wait(0.1) return e.wrap(roblox.Instance.new("HumanoidDescription")) end
	e.METHODS.Players.CreateHumanoidModelFromDescriptionAsync = function(_, _, rig) e:wait(0.3) assert(tostring(rig):find("R6"), "not an R6 body") return e.wrap(character("Tester")) end
	e.METHODS.Player.LoadCharacterAsync = function() error("that would make them R15") end
	e.METHODS.Player.LoadCharacter = e.METHODS.Player.LoadCharacterAsync
	-- the other parts of a body follow its root
	local offs = {}
	e.GET.Humanoid.HipHeight = function() return 0 end
	local stride = 0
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
		local going = me.move and me.move.Magnitude > 0.1 and hum.WalkSpeed or 0
		stride += going / 60 * 0.62
		for p, o in offs[root] do
			local l = going > 0 and not e.still and LIMBS[p.Name]
			p.CFrame = root.CFrame * (l and CF.new(l[1]) * CF.Angles(math.sin(stride) * l[2] * 0.95, 0, 0) * CF.new(-l[1]) * o or o)
		end
	end }
	local ss = game_:GetService("ServerScriptService")
	-- in the game he leaves you in peace for minutes; the tests can't wait that long (tests/play/late.luau is the one that looks at it)
	local Roam = e:require(ss.Server.Roam, "server")
	assert(Roam.QUIETEST >= 120, "no time to explore")
	if not require("@lune/process").env.REAL then Roam.QUIETEST, Roam.QUIET, Roam.AFTER, Roam.NOTHING = 12, 18, { 10, 20 }, { 10, 20 } end
	if opt.before then opt.before(Roam) end
	e:start(ss.Server.Main, "server")
	e:join()
	for _ = 1, 40 do e:frame(1 / 60) end
	e.client = game_:GetService("StarterPlayer").StarterPlayerScripts.Client
	e:start(e.client.Main, "client")
	return e
end
