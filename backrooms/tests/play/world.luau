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
	-- (the library's own recordings aren't in there: 9 s, and only the piece that is asked for)
	local function len(i) return LEN[byId[i.SoundId] or ""] or i.SoundId:find("%d") and 9 or 0 end
	local function from(i) return i.PlaybackRegionsEnabled and i.PlaybackRegion.Min or 0 end
	local function to(i) return i.PlaybackRegionsEnabled and math.min(i.PlaybackRegion.Max, len(i)) or len(i) end
	local function pos(i) local s = x(i) if not s.on then return s.at end local p = s.at + (e.now - s.t0) * s.v if i.Looped then if i.PlaybackRegionsEnabled then local r = i.LoopRegion return p < r.Max and p or r.Min + (p - r.Min) % (r.Max - r.Min) end return p % len(i) end if p >= to(i) then s.on = false s.at = 0 return 0 end return p end
	e.METHODS.Sound = {
		Play = function(p) local i = e.unwrap(p) local s = x(i) s.on, s.at, s.t0 = true, from(i), e.now if e.heard then e.heard(byId[i.SoundId] or i.Name, i) end end,
		Stop = function(p) local s = x(e.unwrap(p)) s.on, s.at = false, 0 end,
	}
	e.GET.Sound = { IsPlaying = function(i) pos(i) return x(i).on end, TimePosition = pos, TimeLength = len, PlaybackSpeed = function(i) return x(i).v end }
	e.SET.Sound = { TimePosition = function(i, v) local s = x(i) s.at, s.t0 = v, e.now end, PlaybackSpeed = function(i, v) local s = x(i) s.at, s.t0 = pos(i), e.now s.v = v end }
	e.SET.RemoteFunction = { OnServerInvoke = function(i, f) store(i).f = f end }
	e.METHODS.RemoteFunction = { InvokeServer = function(p, ...) e:wait(0.06) local was = e.cx e.cx = "server" local r = table.pack(store(e.unwrap(p)).f(e.player, ...)) e.cx = was e:wait(0.03) return table.unpack(r, 1, r.n) end }
	-- the sizes and joints of a real avatar (R6)
	local TURN = { [0] = { -1, 0, 0, 0, 0, 1, 0, 1, 0 }, [1] = { 0, 0, 1, 0, 1, 0, -1, 0, 0 }, [-1] = { 0, 0, -1, 0, 1, 0, 1, 0, 0 } }
	local JOINTS = { { "RootJoint", "HumanoidRootPart", "Torso", V.zero, V.zero, 0 }, { "Neck", "Torso", "Head", V.new(0, 1, 0), V.new(0, -.5, 0), 0 },
		{ "Right Shoulder", "Torso", "Right Arm", V.new(1, .5, 0), V.new(-.5, .5, 0), 1 }, { "Left Shoulder", "Torso", "Left Arm", V.new(-1, .5, 0), V.new(.5, .5, 0), -1 },
		{ "Right Hip", "Torso", "Right Leg", V.new(1, -1, 0), V.new(.5, 1, 0), 1 }, { "Left Hip", "Torso", "Left Leg", V.new(-1, -1, 0), V.new(-.5, 1, 0), -1 } }
	e.GET.Motor6D = { Transform = function(i) return store(i).turn or CF.new() end }
	e.SET.Motor6D = { Transform = function(i, v) store(i).turn = v end }
	local LIMBS = { ["Left Arm"] = V.new(-1.5, .5, 0), ["Right Arm"] = V.new(1.5, .5, 0), ["Left Leg"] = V.new(-.5, -1, 0), ["Right Leg"] = V.new(.5, -1, 0) }
	local function character(name)
		local m = roblox.Instance.new("Model") m.Name = name
		local function part(n, s, at) local p = roblox.Instance.new("Part") p.Name = n p.Size = s p.CFrame = CF.new(at + V.new(0, 3, 0)) p.Parent = m return p end
		local root = part("HumanoidRootPart", V.new(2, 2, 1), V.new(0, 0, 0)) root.Transparency = 1 root.CanCollide = false
		local head, chest = part("Head", V.new(2, 1, 1), V.new(0, 1.5, 0)), part("Torso", V.new(2, 2, 1), V.new(0, 0, 0))
		for n, l in LIMBS do part(n, V.new(1, 2, 1), l - V.new(0, n:find("Arm") and .5 or 1, 0)) end
		for _, j in JOINTS do local m6 = roblox.Instance.new("Motor6D") m6.Name = j[1] m6.Part0, m6.Part1 = m[j[2]], m[j[3]] local r = TURN[j[6]] m6.C0, m6.C1 = CF.new(j[4].X, j[4].Y, j[4].Z, table.unpack(r)), CF.new(j[5].X, j[5].Y, j[5].Z, table.unpack(r)) m6.Parent = m[j[2]] end
		do local a = roblox.Instance.new("LocalScript") a.Name = "Animate" a.Parent = m end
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
	-- the joints hold a body together, turned the way the game turns them
	local offs = {}
	e.pose = function(m)
		m = e.unwrap(m)
		for _, j in JOINTS do
			local on, p = m:FindFirstChild(j[2]), m:FindFirstChild(j[3])
			local m6 = on and on:FindFirstChild(j[1])
			if p and m6 then p.CFrame = on.CFrame * m6.C0 * (store(m6).turn or CF.new()) * m6.C1:Inverse() end
		end
		for _, p in m:GetDescendants() do
			if p:IsA("BasePart") and p.Parent ~= m then
				if not offs[p] then offs[p] = m.Torso.CFrame:Inverse() * p.CFrame end
				p.CFrame = m.Torso.CFrame * offs[p]
			end
		end
	end
	e.GET.Humanoid.HipHeight = function() return 0 end
	local me = { yaw = 0, pitch = 0, move = nil }
	e.me = me
	e.bound.RobloxCamera = { p = 200, f = function()
		local cam = e.camera
		if tostring(cam.CameraType):find("Scriptable") then return end
		local c = e.player.Character
		local root, h = c and c:FindFirstChild("HumanoidRootPart"), c and c:FindFirstChildOfClass("Humanoid")
		if not root then return end
		local eye = root.CFrame.Position + V.new(0, 1.5 + (root.Size.Y - 2) / 2, 0) + h.CameraOffset
		if me.follow then -- what the game has turned it to stays, as with Roblox's own
			local look = cam.CFrame.LookVector
			me.yaw, me.pitch = math.atan2(-look.X, -look.Z), math.asin(math.clamp(look.Y, -1, 1))
		end
		if me.spin then -- like Roblox's own: it turns on from wherever the camera looks now
			local look = cam.CFrame.LookVector
			me.yaw = math.atan2(-look.X, -look.Z) + me.spin
		end
		cam.CFrame = CF.new(eye) * CF.Angles(0, me.yaw, 0) * CF.Angles(me.pitch, 0, 0)
	end }
	e.bound.Body = { p = 100, f = function()
		local c = e.player.Character
		local root = c and e.unwrap(c):FindFirstChild("HumanoidRootPart")
		if not root then return end
		local hum = c:FindFirstChildOfClass("Humanoid")
		hum:Move(me.move or V.new(0, 0, 0))
		if not root.Anchored then root.CFrame = CF.new(root.CFrame.Position) * CF.Angles(0, me.yaw, 0) end
		e.pose(root.Parent)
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
