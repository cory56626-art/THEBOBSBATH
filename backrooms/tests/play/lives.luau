-- plays whole lives: walks about, sees him, runs or stands still, gets caught, wakes up again; checks everything along the way
local process = require("@lune/process")
local V, CF = require("@lune/roblox").Vector3, require("@lune/roblox").CFrame
local bodies, lowest, lowName
local e = require("./world")(require("@lune/process").env.PLACE or "game.rbxl")
local plan = process.args[1] or "stand"
local mins = tonumber(process.args[2] or "2")
math.randomseed(tonumber(process.args[3] or "1"))
local function client(n) return e:require(e.client[n], "client") end
local Him, Ears = client("Him"), client("Ears")
local Place = client("Him") and e:require(e.game:GetService("ReplicatedStorage").Shared.Place, "client")
local Kill = e:require(e.game:GetService("ReplicatedStorage").Shared.Kill, "client")
local Beat = e:require(e.game:GetService("ReplicatedStorage").Shared.Beat, "client")
local log, last = {}, ""
local t = 0
local function say(...) print(string.format("%6.1f  %s", t, string.format(...))) end
e.heard = function(id) if id ~= "steps" then say("sound: %s", tostring(id)) end end
local way, step
local maxJump, lastRoot, lastHead, headJump = 0, nil, nil, 0
local syncWorst, wallMax, muffledClear = 0, 0, 0
local gui
local bones = {}
local lastPose
local poseJump = 0
local function flat(a, b) return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2) end
local was = ""
for i = 1, math.floor(mins * 60 * 60) do
	local dt = 1 / 60
	t += dt
	local c = e.player.Character
	local root = c and c:FindFirstChild("HumanoidRootPart")
	local s = Ears.state()
	if root then
		local p = root.Position
		-- walk about; when he runs, do what the plan says
		if not way or step > #way then
			local list = Place.around(p.X, p.Z, 20, 120) local q = list[math.random(#list)]
			way, step = Place.way(p.X, p.Z, q[1], q[2]), 1
		end
		local g = way and way[step]
		local dir = V.new(0, 0, 0)
		if g then
			dir = V.new(g[1] - p.X, 0, g[2] - p.Z)
			if dir.Magnitude < 1 then step += 1 else dir = dir.Unit end
		end
		local n = Him.now
		if plan == "stand" and n.mode == "run" then
			dir = V.new(0, 0, 0)
			local h = Him.root.Position
			e.me.yaw = math.atan2(-(h.X - p.X), -(h.Z - p.Z))
		elseif dir.Magnitude > 0.1 then
			local want = math.atan2(-dir.X, -dir.Z)
			local d = (want - e.me.yaw + math.pi) % (2 * math.pi) - math.pi
			e.me.yaw += math.clamp(d, -3 * dt, 3 * dt)
		end
		if plan == "run" and n.mode == "run" and n.who == 1 and not e.shift then e.shift = true e:key("LeftShift", true) end
		if e.shift and n.mode ~= "run" then e.shift = false e:key("LeftShift", false) end
		e.me.move = dir
	end
	e:frame(dt)
	local n = Him.now
	if n.mode ~= was then
		local p = root and root.Parent and root.Position or V.new(0, 0, 0)
		say("he: %-7s you are %.0f studs away", n.mode, flat(Him.root.Position, p))
		was = n.mode
	end
	-- nothing may jump
	if lastRoot then
		local j = flat(Him.root.Position, lastRoot)
		if j > maxJump and t > 1 then maxJump = j if j > 1.2 then say("JUMP %.2f in %s", j, n.mode) end end
	end
	lastRoot = Him.root.Position
	local pose = {}
	for _, b in e.unwrap(e.workspace):FindFirstChild("Remainder"):GetDescendants() do
		if b:IsA("Bone") then pose[b.Name] = e.store(b).tf end
	end
	if lastPose then
		for k, v in pose do
			local a = lastPose[k]
			if a then
				local r = a:Inverse() * v
				local ang = math.deg(math.acos(math.clamp((r.XVector.X + r.YVector.Y + r.ZVector.Z - 1) / 2, -1, 1)))
				if ang > (poseJump) and not (Him.mine and Him.time - n.since < 0.3) and t > 1 and not (n.mode == "stand" and Him.time - n.since < 1.2) then poseJump = ang if ang > 50 then say("%s snaps %.0f degrees in one frame during %s (%.2f s in)", k, ang, n.mode, Him.time - n.since) end end
			end
		end
	end
	lastPose = pose
	-- what is left of you: nothing of it under the floor, and never more of it than three
	local blue = Him.mine and Him.time - Him.mine.since >= Kill.OFF
	local many = 0
	for _, body in e.unwrap(e.workspace):GetChildren() do
		if body.Name ~= "Body" or not body:FindFirstChild("Torso") or body:GetAttribute("Light") ~= nil then continue end -- (the Familiar has one of its own)
		many += 1
		for _, p in body:GetChildren() do
			if p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
				local c = p.CFrame
				if c ~= c then say("the body is nowhere") end
				if c.Position.Y < (lowest or 9) then lowest, lowName = c.Position.Y, string.format("%s, %.2f s into %s", p.Name, Him.time - n.since, n.mode) end
			end
		end
	end
	bodies = math.max(bodies or 0, many)
	if many > 4 then say("%d bodies", many) end
	-- sound and feet on the same clock
	local does = Him.playing
	if (does == "run" or does == "walk" or does == "prowl") and Him.age > 0.4 and not blue then
		local s_ = s[does]
		local L = Beat[does].length
		local off = math.abs((s_.TimePosition - Beat.at(does, Him.age, Him.from) + L / 2) % L - L / 2)
		syncWorst = math.max(syncWorst, off)
		if does == "run" and not (Him.mine and Him.time - Him.mine.since < 0.1) and not s.scream.IsPlaying then say("NO SCREAM while he runs") end
	end
	if does ~= "run" and s.scream.IsPlaying and Him.age > 0.1 and not (does == "stand" and Him.age < 0.5) then say("SCREAM goes on during %s", n.mode) end
	local cam = e.camera.CFrame.Position
	if Place.clear(cam.X, cam.Z, Him.root.Position.X, Him.root.Position.Z) then clearFor = (clearFor or 0) + dt else clearFor = 0 end
	if clearFor > 0.5 then muffledClear = math.max(muffledClear, s.wall) end
	wallMax = math.max(wallMax, s.wall)
end
print(string.format("biggest move in a frame %.2f studs, biggest turn of a bone %.0f degrees, sound off by at most %.0f ms, muffled %.2f behind walls and at most %.2f in the open", maxJump, poseJump, syncWorst * 1000, wallMax, muffledClear))
print(string.format("%d bodies at once, the middle of their lowest part %.2f studs high (%s)", bodies or 0, lowest or -1, tostring(lowName)))
local n = 0 for k in e.faults do n += 1 print("FAULT", k) end print("faults", n)
