--!strict
-- The dummies' faces, on each client: eyes that blink, dart about and follow whoever is near, brows, lids and a jaw that
-- show what it's going through (scared, angry, hurt, knocked out), a mouth that moves when it talks, and the glow in a
-- robot's or a skeleton's eyes, which flickers when it's hit and goes out when it dies.
-- The head's nine face bones are turned a little every frame (Bone.Transform), only for faces near enough to see. Whoever
-- the eyes settle on goes into Gaze, and DummyAnim turns the head after them.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")

local FxRemote = RS:WaitForChild("Net"):WaitForChild("Fx") :: RemoteEvent
local Gaze = require(script.Parent:WaitForChild("Gaze"))
local folder = workspace:WaitForChild("Dummies")

local SEE = 85 -- studs: past this a face is a few pixels
local rad = math.rad

-- how each mood holds the face, in degrees (jaw down is negative; the upper lid opens with +, the lower one closes with +;
-- brow `tilt` + is a frown, - is worry; `raise` lifts the brows, in studs)
type Pose = { jaw: number, lid: number, low: number, tilt: number, raise: number, side: number? }
local MOOD: { [string]: Pose } = {
	calm = { jaw = -1, lid = 0, low = 0, tilt = 0, raise = 0 },
	happy = { jaw = -7, lid = -5, low = 13, tilt = -4, raise = 0.035 },
	curious = { jaw = -3, lid = 6, low = -2, tilt = -4, raise = 0.03, side = 0.05 },
	grumpy = { jaw = -1, lid = -13, low = 7, tilt = 14, raise = -0.03 },
	wary = { jaw = -5, lid = 8, low = -4, tilt = -11, raise = 0.035 },
	scared = { jaw = -24, lid = 14, low = -10, tilt = -16, raise = 0.07 },
	angry = { jaw = -8, lid = -20, low = 14, tilt = 24, raise = -0.045 },
	pain = { jaw = -18, lid = -44, low = 22, tilt = 10, raise = -0.03 },
	strain = { jaw = -9, lid = -24, low = 15, tilt = 13, raise = -0.03 },
	weak = { jaw = -8, lid = -26, low = 4, tilt = -13, raise = 0.01 },
	out = { jaw = -15, lid = -66, low = 16, tilt = -9, raise = 0 },
	dead = { jaw = -20, lid = -42, low = 9, tilt = -7, raise = 0 },
}

type Face = {
	model: Model,
	head: BasePart,
	bones: { [string]: Bone },
	jaw: number, lid: number, low: number, tilt: number, raise: number, side: number, pitch: number, yaw: number, -- now
	seed: number,
	blink: number, -- when the next (or this) blink starts
	pain: number, -- until when it winces
	shock: number, -- until when it's wide-eyed
	talk: number, -- until when it's talking
	lookAt: number, -- when to look somewhere else
	at: BasePart?, -- who it's looking at
	glance: Vector2, -- or just where (pitch, yaw)
	glow: { { sa: any, base: number } }?,
	flicker: number, -- until when the glow flickers
	lit: number, -- how bright it is now
	frame: number,
}
local faces: { [Model]: Face } = {}

local function rnd(a: number, b: number): number
	return a + math.random() * (b - a)
end

local function track(m: Instance)
	if not m:IsA("Model") or faces[m] then
		return
	end
	local head = m:WaitForChild("Head", 5)
	if not head or not head:IsA("BasePart") or not head:FindFirstChild("Jaw", true) then
		return
	end
	local bones: { [string]: Bone } = {}
	for _, b in head:GetDescendants() do
		if b:IsA("Bone") then
			bones[b.Name] = b
		end
	end
	local glow = {}
	for _, sa in m:GetDescendants() do
		if sa:IsA("SurfaceAppearance") then
			local ok, base = pcall(function()
				return (sa :: any).EmissiveStrength
			end)
			if ok and type(base) == "number" and base > 0 and tostring((sa :: any).EmissiveMaskContent):find("%d%d%d") then
				table.insert(glow, { sa = sa, base = base })
			end
		end
	end
	local now = os.clock()
	local f: Face = { model = m, head = head, bones = bones, jaw = -1, lid = 0, low = 0, tilt = 0, raise = 0, side = 0, pitch = 0,
		yaw = 0, seed = math.random() * 100, blink = now + rnd(0.5, 4), pain = 0, shock = 0, talk = 0, lookAt = 0,
		glance = Vector2.zero, glow = if #glow > 0 then glow else nil, flicker = 0, lit = 1, frame = math.random(4) }
	faces[m] = f
	m:GetAttributeChangedSignal("SpeechAt"):Connect(function()
		local text = m:GetAttribute("Speech")
		if type(text) == "string" then
			f.talk = os.clock() + math.clamp(#text * 0.06, 0.8, 3.2)
		end
	end)
	m:GetAttributeChangedSignal("Thought"):Connect(function()
		if m:GetAttribute("Thought") == "Startled" then
			f.shock = os.clock() + 1.1
		end
	end)
end

folder.ChildAdded:Connect(function(m)
	task.spawn(track, m)
end)
folder.ChildRemoved:Connect(function(m)
	faces[m :: Model] = nil
	Gaze[m] = nil
end)
for _, m in folder:GetChildren() do
	task.spawn(track, m)
end

FxRemote.OnClientEvent:Connect(function(kind: string, info: any)
	local f = type(info) == "table" and info.model and faces[info.model]
	if not f then
		return
	end
	local now = os.clock()
	if kind == "hit" then
		local amount = if type(info.amount) == "number" then info.amount else 0
		if amount > 3 then
			f.pain = math.max(f.pain, now + math.clamp(0.35 + amount / 35, 0.4, 2.2))
			f.flicker = now + math.clamp(amount / 40, 0.25, 1)
		end
	elseif kind == "bone" then
		f.pain = now + 2.6
	elseif kind == "stagger" then
		f.shock = math.max(f.shock, now + 0.5)
	end
end)

-- what it feels: the worst thing going on
local function moodOf(f: Face, now: number): string
	local m = f.model
	local st = m:GetAttribute("State")
	if st == "dead" then
		return "dead"
	elseif m:GetAttribute("Awake") == false then
		return "out"
	elseif now < f.pain then
		return "pain"
	elseif now < f.shock then
		return "scared"
	end
	local health = m:GetAttribute("Health")
	local weak = type(health) == "number" and health < 40
	if st == "down" or st == "ride" then
		local v = f.head.AssemblyLinearVelocity
		if v.Magnitude > 16 or st == "ride" then
			return "scared" -- it's flying
		end
		return if weak then "weak" else "strain"
	elseif st == "getup" then
		return "strain"
	end
	local thought = tostring(m:GetAttribute("Thought") or "")
	if thought == "Annoyed" then
		return "angry"
	elseif thought == "Backing away" then
		return "scared"
	elseif thought == "Startled" or thought == "Taking shelter" then
		return "wary"
	elseif weak then
		return "weak"
	elseif now < f.talk or thought:find("^Thanks") or thought:find("^Catching up") or thought == "Chatting" or thought == "Walking with you" then
		return "happy"
	elseif thought == "Investigating" or thought == "Watching" or thought:find("^Checking in") then
		return "curious"
	end
	local persona = m:GetAttribute("Persona")
	return if persona == "angry" then "grumpy" elseif persona == "scared" then "wary" else "calm"
end

-- somewhere new to look: who it's talking to, whoever is close and not behind it, or just off to one side
local function chooseLook(f: Face, now: number, keen: boolean)
	f.lookAt = now + rnd(0.9, if keen then 2.4 else 3.4)
	f.at = nil
	local root = f.model:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root and (keen or math.random() < 0.6) then
		local best = 26
		local function consider(head: Instance?, within: number)
			if head and head:IsA("BasePart") then
				local d = root.CFrame:PointToObjectSpace(head.Position)
				if d.Magnitude < math.min(best, within) and d.Z < d.Magnitude * 0.2 then
					best = d.Magnitude
					f.at = head
				end
			end
		end
		if f.model:GetAttribute("Thought") == "Chatting" then
			for other, o in faces do
				if other ~= f.model then
					consider(o.head, 13)
				end
			end
		end
		if not f.at then
			for _, p in Players:GetPlayers() do
				consider(p.Character and p.Character:FindFirstChild("Head"), 26)
			end
		end
	end
	Gaze[f.model] = f.at
	f.glance = Vector2.new(rnd(-7, 6), rnd(-17, 17))
end

local CF, A = CFrame.new, CFrame.Angles
local shown = 0

local function draw(f: Face, now: number, dt: number)
	local name = moodOf(f, now)
	local pose = MOOD[name]
	local awake = name ~= "out" and name ~= "dead"
	-- the eyes
	local pitch, yaw = 16, 0 -- rolled up
	if awake then
		if now > f.lookAt then
			chooseLook(f, now, name == "angry" or name == "scared" or name == "happy" or name == "curious")
		end
		local at = f.at
		if at and at.Parent then
			local d = f.head.CFrame:PointToObjectSpace(at.Position) - Vector3.new(0, 0.25, -0.5)
			pitch = math.clamp(math.deg(math.asin(math.clamp(d.Unit.Y, -1, 1))), -16, 15)
			yaw = math.clamp(math.deg(math.atan2(-d.X, -d.Z)), -24, 24)
		else
			pitch, yaw = f.glance.X, f.glance.Y
		end
	end
	local jaw, lid, low = pose.jaw, pose.lid + pitch * 0.35, pose.low + pitch * 0.2
	if awake and now < f.talk then
		jaw = -3 - 15 * math.abs(math.noise(now * 6.5, f.seed))
	elseif name == "scared" then
		jaw += 5 * math.noise(now * 9, f.seed)
	elseif name == "weak" or name == "strain" then
		jaw += 4 * math.sin(now * 5 + f.seed) -- out of breath
	end
	-- each one eases to where it's going: eyes snap, brows are slow
	local function to(x: number, goal: number, speed: number): number
		return x + (goal - x) * (1 - math.exp(-speed * dt))
	end
	f.jaw = to(f.jaw, jaw, if now < f.talk then 26 else 15)
	f.lid = to(f.lid, lid, 22)
	f.low = to(f.low, low, 18)
	f.tilt = to(f.tilt, pose.tilt, 13)
	f.raise = to(f.raise, pose.raise, 13)
	f.side = to(f.side, pose.side or 0, 9)
	f.pitch = to(f.pitch, pitch, if awake then 38 else 4)
	f.yaw = to(f.yaw, yaw, if awake then 38 else 4)
	-- a blink: shut in a blink, open a little slower
	local shut = 0
	if awake and now >= f.blink then
		local t = now - f.blink
		shut = if t < 0.06 then t / 0.06 elseif t < 0.1 then 1 else math.max(0, 1 - (t - 0.1) / 0.12)
		if t > 0.22 then
			f.blink = now + (if math.random() < 0.15 then 0.12 else rnd(1.6, 6))
		end
	end
	local up, dn = f.lid + (-66 - f.lid) * shut, f.low + (16 - f.low) * shut
	local b = f.bones
	local eye = A(rad(f.pitch), rad(f.yaw), 0)
	if b.Jaw then
		b.Jaw.Transform = A(rad(math.min(f.jaw, 0)), 0, 0)
	end
	if b.EyeR and b.EyeL then
		b.EyeR.Transform = eye
		b.EyeL.Transform = eye
	end
	if b.LidR and b.LidL then
		b.LidR.Transform = A(rad(up), 0, 0)
		b.LidL.Transform = A(rad(if name == "dead" then up - 14 else up), 0, 0)
	end
	if b.LowR and b.LowL then
		b.LowR.Transform = A(rad(dn), 0, 0)
		b.LowL.Transform = A(rad(dn), 0, 0)
	end
	if b.BrowR and b.BrowL then
		b.BrowR.Transform = CF(0, f.raise + f.side, 0) * A(0, 0, rad(f.tilt))
		b.BrowL.Transform = CF(0, f.raise, 0) * A(0, 0, rad(-f.tilt))
	end
	-- the glow
	local glow = f.glow
	if glow then
		local lit = 1
		if name == "dead" then
			lit = if now < f.flicker + 1.2 and math.noise(now * 21, f.seed) > 0.1 then 0.7 else 0
		elseif name == "out" then
			lit = 0.16 + 0.1 * math.sin(now * 2.2)
		elseif now < f.flicker then
			lit = if math.noise(now * 26, f.seed) > 0 then 1.5 else 0.2
		end
		if math.abs(lit - f.lit) > 0.04 then
			f.lit = lit
			local ok = pcall(function()
				for _, g in glow do
					g.sa.EmissiveStrength = g.base * lit
				end
			end)
			if not ok then
				f.glow = nil
			end
		end
	end
end

RunService.PreSimulation:Connect(function(dt)
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	local now = os.clock()
	local eye = cam.CFrame.Position
	shown = 0
	for m, f in faces do
		if not m.Parent then
			faces[m] = nil
			continue
		end
		local dist = (f.head.Position - eye).Magnitude
		if dist > SEE then
			Gaze[m] = nil
			continue
		end
		-- every frame up close, every second or fourth further off
		f.frame += 1
		local every = if dist < 26 then 1 elseif dist < 50 then 2 else 4
		if f.frame % every ~= 0 then
			continue
		end
		local _, seen = cam:WorldToViewportPoint(f.head.Position)
		if not seen then
			continue
		end
		shown += 1
		draw(f, now, math.min(dt * every, 0.2))
	end
end)

_G.DummyFaceStatus = function(): string
	local n = 0
	for _ in faces do
		n += 1
	end
	return string.format("faces=%d drawn=%d", n, shown)
end
