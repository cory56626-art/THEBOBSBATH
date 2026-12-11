-- Helper bots: other "wanderers" who came into Level 0 with you. Real R15 avatars (popular catalog clothes and hair,
-- mixed at random) with Roblox's own animations, a flashlight each, and a mind of their own:
--   follow    they stay with whoever brought them, a few steps behind, and look around when you stop
--   warn      when one sees or hears the Pacer it shouts (and says where it is), when the lights die it says so
--   flee/hide they run from it, or duck into a closet if there's time, and come out when it's quiet
--   help      they point out closets, share what they've worked out about it, hide when you hide, and a brave one
--             will run at it and shout to pull it off you
--   chat      they talk like players (lowercase, typos, typing time) and answer you: "follow", "wait", "hide",
--             "look around", "hi", "where is it"
-- The Pacer hunts them exactly like players (they're targets too, with negative ids, and its habits for them aren't
-- saved). When one is caught it's lifted and dropped; it comes back a minute later near you.
--   local bots = Bots.new(ctx)    -- ctx: world, grid, nav, data, C, brain, cabinets, noise, swing, fire, chat
--   bots:spawnFor(player, n)  bots:update(dt)  bots:caught(id)  bots:onEvent(e)  bots:heard(player, text)
--   bots:removeFor(player)  bots:count()  bots:nameOf(id)  bots:model(id)

local Players = game:GetService("Players")
local PhysicsService = game:GetService("PhysicsService")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Looks = require(script.Parent:WaitForChild("BotLooks"))

local Bots = {}
Bots.__index = Bots

local MAX_TOTAL = 6

local NAMES = {
	{ "jayden_2013", "jay" }, { "kaylee_xox", "Kaylee" }, { "NoobMaster_771", "NoobMaster_771" }, { "itz_mochii", "mochi" },
	{ "BaconHair_Gamer", "bacon" }, { "Zyrex_YT", "Zyrex" }, { "lilpeachy09", "peachy" }, { "Dxrk_Soul", "dxrk" },
	{ "Tyler_2k12", "Tyler" }, { "bloxy_ella", "Ella" }, { "CoolKid4826", "CoolKid4826" }, { "xo_bree", "bree" },
	{ "Mr_Toast", "toast" }, { "Jakey_Plays", "Jake" }, { "sophie_bear12", "Sophie" }, { "NotAGuest_9", "NotAGuest_9" },
	{ "marcus2011", "marcus" }, { "Luna_Starz", "Luna" }, { "pizzaboy_88", "pizza" }, { "Aiden_Gamez", "Aiden" },
	{ "frostbyte_x", "frost" }, { "emily_rblx", "Em" }, { "Kai_Zen", "Kai" }, { "bubbletea_luv", "boba" },
}
local COLORS = { "#ff7a7a", "#7ab8ff", "#8ee68e", "#ffd36b", "#d79bff", "#7fe3e0", "#ffa86b", "#f59bd0" }
local SKIN = {
	Color3.fromRGB(255, 204, 153), Color3.fromRGB(234, 184, 146), Color3.fromRGB(204, 142, 105),
	Color3.fromRGB(160, 102, 71), Color3.fromRGB(105, 64, 40), Color3.fromRGB(245, 205, 48), Color3.fromRGB(253, 234, 141),
}

local LINES = {
	greet = { "hi", "yo", "hii", "hey", "sup", "hello", "heyy" },
	join = { "ill stick with u", "lead the way", "where do we even go", "im following u", "this place is huge",
		"ok lets go", "stay close ok" },
	idle = { "this place is so weird", "why is the carpet wet", "the humming is so annoying", "how big is this place",
		"all the rooms look the same", "i think we been here already", "is there even an exit", "smells like old carpet lol",
		"i hate the yellow", "wait was that a noise", "these lights hurt my eyes", "its so quiet", "we r so lost lol",
		"do u think its following us", "i keep hearing buzzing" },
	spot = { "RUN", "RUNNN", "ITS HERE", "omg omg omg", "GO GO GO", "BRO RUN", "ITS RIGHT THERE", "the bulb thing!!",
		"NOPE", "RUN RUN RUN" },
	spotDir = { "ITS {dir}", "its {dir} RUN", "{dir}!! go", "IT CAME FROM {dir}" },
	near = { "its close RUN", "i hear it MOVE", "its coming", "RUN its right here somewhere", "GO GO" },
	hear = { "did u hear that", "what was that", "shh", "footsteps...", "its close i can hear it", "stop moving",
		"thats its footsteps" },
	click = { "it clicked...", "the footsteps stopped", "its looking for us", "dont move", "shhhh it went quiet" },
	hide = { "HIDE", "get in a closet!!", "in here", "im hiding", "closet closet closet" },
	hidden = { "im in a closet", "shhh", "dont come in here lol", "dont let it see u" },
	leave = { "is it gone?", "ok i think its gone", "coast is clear", "we good?", "ok its gone i think",
		"that was close" },
	closet = { "theres a closet here", "closet here if we need it", "found a closet btw", "remember this closet" },
	distract = { "HEY OVER HERE", "COME GET ME", "IM OVER HERE U BULB HEAD", "ill distract it GO", "HEY LIGHTBULB" },
	caught = { "NOOO", "it got me", "AAAAA", "bruh", "tell my mom", "noooo the strings", "HELP" },
	leaderDied = { "nooo", "it got u", "rip", "OMG", "bro it got u", "noo ur back right" },
	respawn = { "im back", "ok im back where r u", "that thing is so fast bro", "never doing that again",
		"im back lol where did u go" },
	regroup = { "where r u", "wait up", "coming", "dont leave me", "wait for me", "where did u go" },
	blackout = { "WHO TURNED OFF THE LIGHTS", "its so dark", "turn ur flashlight on", "i cant see anything", "uh oh",
		"lights r out" },
	dark = { "its dark here", "flashlight on", "i dont like this part", "why r the lights off here" },
	okFollow = { "ok", "coming", "k", "following", "right behind u" },
	okWait = { "ok ill wait", "k", "waiting", "ok dont be long" },
	okHide = { "ok hiding", "on it", "k" },
	okExplore = { "ok ill look around", "splitting up is a bad idea but ok", "ok ill check over here" },
	where = { "idk", "i havent seen it", "no idea", "it was {dir} last time" },
	tips = { "it learns where u hide so switch closets", "if u hear a click it goes quiet thats when its looking",
		"sprinting is loud it can hear u", "if it sees u get in a closet it'll check that one",
		"it cuts u off if u always turn the same way", "it sees in the dark so flashlight doesnt matter" },
}

local function dist(ax: number, az: number, bx: number, bz: number): number
	return math.sqrt((ax - bx) ^ 2 + (az - bz) ^ 2)
end

local function pick(list: { any }): any
	return list[math.random(1, #list)]
end

-- like someone typing fast: now and then a letter goes missing or two swap
local function typo(s: string): string
	if #s < 5 or s:upper() == s or math.random() > 0.12 then
		return s
	end
	local i = math.random(2, #s - 1)
	if math.random() < 0.5 then
		return s:sub(1, i - 1) .. s:sub(i + 1)
	end
	return s:sub(1, i - 1) .. s:sub(i + 1, i + 1) .. s:sub(i, i) .. s:sub(i + 2)
end

pcall(function()
	PhysicsService:RegisterCollisionGroup("Bots")
	PhysicsService:RegisterCollisionGroup("Players")
end)
PhysicsService:CollisionGroupSetCollidable("Bots", "Bots", false)
PhysicsService:CollisionGroupSetCollidable("Bots", "Players", false)

function Bots.new(ctx: any)
	local folder = Instance.new("Folder")
	folder.Name = "Bots"
	folder.Parent = workspace
	return setmetatable({ ctx = ctx, list = {} :: { any }, byId = {} :: { [number]: any }, nextId = -1,
		folder = folder, usedNames = {}, chatAt = 0, blackout = false }, Bots)
end

function Bots.count(self: any): number
	return #self.list
end

function Bots.nameOf(self: any, id: number): string?
	local b = self.byId[id]
	return b and b.display
end

function Bots.model(self: any, id: number): Model?
	local b = self.byId[id]
	return b and b.model
end

-- ------------------------------------------------------------------------------------------------ bodies
local function describe(): HumanoidDescription
	local d = Instance.new("HumanoidDescription")
	d.Shirt = pick(Looks.Shirt)
	d.Pants = pick(Looks.Pants)
	d.HairAccessory = tostring(pick(Looks.Hair))
	if math.random() < 0.25 then
		d.HatAccessory = tostring(pick(Looks.Hat))
	end
	if math.random() < 0.1 then
		d.BackAccessory = tostring(pick(Looks.Back))
	end
	local skin = pick(SKIN)
	d.HeadColor, d.TorsoColor = skin, skin
	d.LeftArmColor, d.RightArmColor, d.LeftLegColor, d.RightLegColor = skin, skin, skin, skin
	return d
end

local function animations(model: Model): { [string]: Animation }
	-- Roblox's default R15 animations ride along in the Animate script the avatar comes with
	local out = {}
	local animate = model:FindFirstChild("Animate")
	if animate then
		for _, key in { "idle", "walk", "run", "jump", "fall", "wave", "point" } do
			local v = animate:FindFirstChild(key)
			local a = v and v:FindFirstChildWhichIsA("Animation")
			if a then
				out[key] = a:Clone()
			end
		end
		animate:Destroy()
	end
	return out
end

-- a flashlight: the beam from the head (steady), a torch in the right hand to hold
local function flashlight(model: Model): SpotLight?
	local head = model:FindFirstChild("Head") :: BasePart?
	local hand = (model:FindFirstChild("RightHand") or model:FindFirstChild("Right Arm")) :: BasePart?
	if not head then
		return nil
	end
	local l = Instance.new("SpotLight")
	l.Name = "Flashlight"
	l.Face = Enum.NormalId.Front
	l.Angle = 50
	l.Range = 55
	l.Brightness = 3
	l.Color = Color3.fromRGB(255, 238, 205)
	l.Shadows = true
	l.Enabled = false
	l.Parent = head
	if hand then
		local torch = Instance.new("Part")
		torch.Name = "Torch"
		torch.Size = Vector3.new(0.28, 0.28, 1.0)
		torch.Color = Color3.fromRGB(38, 38, 40)
		torch.Material = Enum.Material.Metal
		torch.CanCollide = false
		torch.CanQuery = false
		torch.CanTouch = false
		torch.Massless = true
		torch.CFrame = hand.CFrame * (if hand.Name == "Right Arm" then CFrame.new(0, -0.95, -0.5) else CFrame.new(0, -0.15, -0.35))
		local lens = Instance.new("Part")
		lens.Name = "Lens"
		lens.Size = Vector3.new(0.3, 0.3, 0.06)
		lens.Color = Color3.fromRGB(255, 244, 214)
		lens.Material = Enum.Material.SmoothPlastic
		lens.CanCollide = false
		lens.CanQuery = false
		lens.CanTouch = false
		lens.Massless = true
		lens.CFrame = torch.CFrame * CFrame.new(0, 0, -0.52)
		for _, p in { torch, lens } do
			local w = Instance.new("WeldConstraint")
			w.Part0, w.Part1 = hand, p
			w.Parent = p
			p.Parent = model
		end
	end
	return l
end
Bots.flashlight = flashlight

local function setLight(b: any, on: boolean)
	if b.light and b.light.Enabled ~= on then
		b.light.Enabled = on
		local lens = b.model:FindFirstChild("Lens") :: BasePart?
		if lens then
			lens.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
end

-- ------------------------------------------------------------------------------------------------ talking
function Bots.say(self: any, b: any, cat: string, urgent: boolean?, dir: string?)
	local now = os.clock()
	if not b.alive and cat ~= "caught" then
		return
	end
	if not urgent and (now < b.sayAt or now < self.chatAt) then
		return
	end
	local list = LINES[cat]
	local text = pick(list)
	for _ = 1, 3 do
		if text ~= b.lastLine then
			break
		end
		text = pick(list)
	end
	b.lastLine = text
	if text:find("{dir}") then
		text = text:gsub("{dir}", dir or "behind us")
	end
	text = typo(text)
	b.sayAt = now + (if urgent then 2.5 else 7 + math.random() * 8)
	self.chatAt = now + (if urgent then 0.3 else 2.5)
	local typing = if urgent then 0.15 + #text * 0.02 else 0.6 + #text * 0.055
	task.delay(typing, function()
		if b.model.Parent then
			self.ctx.chat(b, text)
		end
	end)
end

-- where (b's view) a point is, as a player would put it
local function direction(b: any, x: number, z: number): string
	local look = b.hrp.CFrame.LookVector
	local dx, dz = x - b.x, z - b.z
	local d = math.sqrt(dx * dx + dz * dz)
	if d < 1e-3 then
		return "right here"
	end
	local f = (dx * look.X + dz * look.Z) / d
	local r = (dx * -look.Z + dz * look.X) / d
	if f > 0.6 then
		return "ahead"
	elseif f < -0.5 then
		return "behind us"
	elseif r > 0 then
		return "on the right"
	end
	return "on the left"
end

-- ------------------------------------------------------------------------------------------------ spawning
local function freeName(self: any): { string }
	for _ = 1, 20 do
		local n = pick(NAMES)
		if not self.usedNames[n[1]] then
			return n
		end
	end
	return pick(NAMES)
end

-- a floor cell near (x, z), a few cells away, out of the Pacer's sight
function Bots.spotNear(self: any, x: number, z: number, minD: number, maxD: number): (number, number)
	local ctx = self.ctx
	local g, brain = ctx.grid, ctx.brain
	local field = ctx.nav:field(x, z, maxD + 8)
	local best, bs = nil, -math.huge
	for i, d in field do
		if d >= minD and d <= maxD and g:walkableIdx(i) then
			local cx, cz = g:centerIdx(i)
			local s = math.random() - (if g:los(cx, cz, brain.body.x, brain.body.z) then 5 else 0)
			if s > bs then
				best, bs = i, s
			end
		end
	end
	if best then
		return g:centerIdx(best)
	end
	return x, z
end

function Bots.spawnOne(self: any, leader: Player, persona: string?, name: { string }?, back: boolean?): any?
	local char = leader.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return nil
	end
	name = name or freeName(self)
	local n = name :: { string }
	self.usedNames[n[1]] = true
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(describe(), Enum.HumanoidRigType.R15)
	end)
	if not ok then
		-- an item didn't load: the same person in plain clothes
		local d = describe()
		d.HairAccessory, d.HatAccessory, d.BackAccessory = "", "", ""
		ok, model = pcall(function()
			return Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
		end)
	end
	if not ok or not model then
		warn("[Pacer] bot body failed: " .. tostring(model))
		return nil
	end
	local m = model :: Model
	m.Name = n[2]
	local hum = m:FindFirstChildOfClass("Humanoid") :: Humanoid
	local root = m:FindFirstChild("HumanoidRootPart") :: BasePart
	hum.DisplayName = n[2]
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	hum.NameDisplayDistance = 70
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hum.WalkSpeed = self.ctx.C.WALK
	hum.JumpPower = 38
	hum.UseJumpPower = true
	hum.BreakJointsOnDeath = true
	local anims = animations(m)
	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = hum
	for _, p in m:GetDescendants() do
		if p:IsA("BasePart") then
			p.CollisionGroup = "Bots"
		end
	end
	local light = flashlight(m)
	local id = self.nextId
	self.nextId -= 1
	m:SetAttribute("BotId", id)
	local x, z = self:spotNear(hrp.Position.X, hrp.Position.Z, 6, 22)
	m:PivotTo(CFrame.new(x, 3.2, z) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
	m.Parent = self.folder
	pcall(function()
		root:SetNetworkOwner(nil)
	end)
	local tracks = {}
	for k, a in anims do
		local ok2, tr = pcall(function()
			return animator:LoadAnimation(a)
		end)
		if ok2 and tr then
			tracks[k] = tr
			tr.Priority = if k == "wave" or k == "point" then Enum.AnimationPriority.Action else Enum.AnimationPriority.Core
			tr.Looped = k == "idle" or k == "walk" or k == "run" or k == "fall"
		end
	end
	local personas = { "brave", "chill", "scared", "smart" }
	local b = {
		id = id, name = n[1], display = n[2], color = COLORS[(-id - 1) % #COLORS + 1], leader = leader,
		persona = persona or personas[(-id - 1) % #personas + 1],
		model = m, hum = hum, hrp = root, tracks = tracks, anim = nil :: string?, light = light, alive = true,
		x = x, z = z, state = "follow", path = nil :: { { number } }?, pi = 1, goalX = x, goalZ = z, repathAt = 0,
		moveAt = 0, stuckFor = 0, sprint = false, stamina = 100, thinkAt = 0, sayAt = os.clock() + 2,
		seeing = false, spotAt = 0, pacerSeenAt = -100, heardAt = -100, px = 0, pz = 0, reactAt = 0,
		cab = nil :: any, hideFor = 15, idleSince = os.clock(), exploreUntil = 0, waitUntil = 0, mode = "follow",
		distractAt = 0, tipAt = os.clock() + 40 + math.random() * 60, mentioned = {}, closetAt = 0, darkSaid = 0,
		lightWant = false, lightAt = 0, lastLine = "", stepAt = 0, vy = 0, offset = (math.random() * 2 - 1) * 1.2,
		target = { id = id, x = x, z = z, vx = 0, vz = 0, alive = true, hidden = nil, safeUntil = os.clock() + 4,
			moving = "still", bot = true },
	}
	hum.Died:Connect(function()
		b.alive = false
		b.target.alive = false
	end)
	table.insert(self.list, b)
	self.byId[id] = b
	self.ctx.world.targets[id] = b.target
	self.ctx.brain:respawned(id)
	task.delay(1 + math.random() * 2, function()
		self:say(b, if back then "respawn" elseif math.random() < 0.5 then "greet" else "join", true)
	end)
	return b
end

function Bots.spawnFor(self: any, leader: Player, n: number)
	for _ = 1, n do
		if #self.list >= MAX_TOTAL then
			break
		end
		task.spawn(function()
			self:spawnOne(leader)
		end)
		task.wait(0.4)
	end
end

function Bots.remove(self: any, b: any)
	local i = table.find(self.list, b)
	if i then
		table.remove(self.list, i)
	end
	self.byId[b.id] = nil
	self.usedNames[b.name] = nil
	self.ctx.world.targets[b.id] = nil
	self.ctx.brain:forget(b.id)
	if b.cab then
		b.cab.occupant = nil
		b.cab.prompt.Enabled = true
		b.cab = nil
	end
	b.alive = false
	b.gone = true
	b.model:Destroy()
end

function Bots.removeFor(self: any, leader: Player)
	for _, b in table.clone(self.list) do
		if b.leader == leader then
			self:remove(b)
		end
	end
end

-- ------------------------------------------------------------------------------------------------ moving
function Bots.go(self: any, b: any, x: number, z: number, sprint: boolean)
	b.sprint = sprint
	if b.path and math.abs(b.goalX - x) < 3 and math.abs(b.goalZ - z) < 3 and os.clock() < b.repathAt then
		return
	end
	b.goalX, b.goalZ = x, z
	b.repathAt = os.clock() + 1.2
	local p = self.ctx.nav:path(b.x, b.z, x, z, { radius = 1 })
	b.path, b.pi = p, 1
end

function Bots.stop(self: any, b: any)
	if b.path then
		b.path = nil
		b.hum:MoveTo(b.hrp.Position)
	end
end

local function play(b: any, name: string, speed: number?)
	local tr = b.tracks[name]
	if b.anim ~= name then
		if b.anim and b.tracks[b.anim] then
			b.tracks[b.anim]:Stop(0.2)
		end
		b.anim = name
		if tr then
			tr:Play(0.2)
		end
	end
	if tr and speed then
		tr:AdjustSpeed(speed)
	end
end

local function emote(b: any, name: string)
	local tr = b.tracks[name]
	if tr and not tr.IsPlaying then
		tr:Play(0.1)
	end
end

function Bots.move(self: any, b: any, dt: number)
	local C = self.ctx.C
	local now = os.clock()
	local v = b.hrp.AssemblyLinearVelocity
	local speed = math.sqrt(v.X * v.X + v.Z * v.Z)
	-- stamina, like a player's
	local sprinting = b.sprint and b.path ~= nil and b.stamina > 0
	if sprinting then
		b.stamina = math.max(0, b.stamina - C.STAMINA_DRAIN * dt)
	else
		b.stamina = math.min(C.STAMINA, b.stamina + C.STAMINA_REGEN * dt)
	end
	b.hum.WalkSpeed = if sprinting then C.SPRINT - 1 elseif b.stamina < 15 then C.WALK * 0.8 else C.WALK
	if b.path then
		local wp = b.path[b.pi]
		while wp and dist(b.x, b.z, wp[1], wp[2]) < 2 do
			b.pi += 1
			wp = b.path[b.pi]
		end
		if not wp then
			self:stop(b)
		elseif now >= b.moveAt then
			b.moveAt = now + 0.25
			b.hum:MoveTo(Vector3.new(wp[1], b.hrp.Position.Y, wp[2]))
		end
		-- stuck on something: hop, then find another way
		if b.path and speed < 1.2 then
			b.stuckFor += dt
			if b.stuckFor > 1.0 then
				b.stuckFor = 0
				b.hum.Jump = true
				b.repathAt = 0
				self:go(b, b.goalX, b.goalZ, b.sprint)
			end
		else
			b.stuckFor = 0
		end
	end
	-- animation
	local st = b.hum:GetState()
	if st == Enum.HumanoidStateType.Freefall then
		play(b, "fall")
	elseif st == Enum.HumanoidStateType.Jumping then
		play(b, "jump")
	elseif speed > 15 then
		play(b, "run", speed / 18)
	elseif speed > 0.6 then
		play(b, "walk", math.max(0.5, speed / 11))
	else
		play(b, "idle")
	end
end

-- ------------------------------------------------------------------------------------------------ closets
local function hideIn(self: any, b: any, cab: any)
	local ctx = self.ctx
	if cab.occupant or b.cab then
		return false
	end
	cab.occupant = { UserId = b.id, bot = b }
	cab.prompt.Enabled = false
	b.cab = cab
	b.state = "hidden"
	b.hideSince = os.clock()
	b.hideFor = 12 + math.random() * 14 + (if b.persona == "scared" then 10 else 0)
	b.target.hidden = cab.data.idx
	self:stop(b)
	local fx, fz = ctx.grid:centerIdx(cab.data.front)
	ctx.noise(fx, fz, ctx.C.NOISE.door, b.id, "door")
	ctx.fire({ kind = "door", cab = cab.data.idx, open = false })
	task.spawn(function()
		ctx.swing(cab, 0.8, 0.15)
		b.hrp.Anchored = true
		b.model:PivotTo(cab.inside)
		setLight(b, false)
		ctx.swing(cab, 0, 0.25)
	end)
	return true
end

local function leaveCloset(self: any, b: any)
	local ctx = self.ctx
	local cab = b.cab
	if not cab then
		return
	end
	b.cab = nil
	b.target.hidden = nil
	local fx, fz = ctx.grid:centerIdx(cab.data.front)
	ctx.noise(fx, fz, ctx.C.NOISE.door, b.id, "door")
	ctx.fire({ kind = "door", cab = cab.data.idx, open = true })
	task.spawn(function()
		ctx.swing(cab, 0.85, 0.18)
		if b.alive and not b.gone then
			b.model:PivotTo(cab.out)
			b.hrp.Anchored = false
		end
		ctx.swing(cab, 0, 0.3)
		cab.occupant = nil
		cab.prompt.Enabled = true
	end)
end

-- the best closet to run to: free, close by walking, and not closer to the Pacer than to b
function Bots.closetFor(self: any, b: any, maxD: number): any?
	local ctx = self.ctx
	local g, body = ctx.grid, ctx.brain.body
	local field = ctx.nav:field(b.x, b.z, maxD)
	local best, bd = nil, math.huge
	for _, cab in ctx.cabinets do
		local d = field[cab.data.front]
		if d and not cab.occupant then
			local fx, fz = g:centerIdx(cab.data.front)
			local pd = dist(fx, fz, body.x, body.z)
			if pd > d * 1.2 + 6 and d < bd then
				best, bd = cab, d
			end
		end
	end
	return best
end

-- somewhere to run: away from the Pacer, not too far, best out of its sight
function Bots.fleeSpot(self: any, b: any): (number?, number?)
	local ctx = self.ctx
	local g, body = ctx.grid, ctx.brain.body
	local field = ctx.nav:field(b.x, b.z, 90)
	local best, bs = nil, -math.huge
	local n = 0
	for i, d in field do
		n += 1
		if n % 3 == 0 and d > 20 and g:walkableIdx(i) then
			local cx, cz = g:centerIdx(i)
			local pd = dist(cx, cz, body.x, body.z)
			-- moving away from it, not past it
			local s = pd - d * 0.55 + (if g:los(cx, cz, body.x, body.z) then -25 else 0) + math.random() * 6
			if s > bs then
				best, bs = i, s
			end
		end
	end
	if best then
		return g:centerIdx(best)
	end
	return nil, nil
end

-- ------------------------------------------------------------------------------------------------ the mind
function Bots.think(self: any, b: any)
	local ctx = self.ctx
	local now = os.clock()
	local g, brain = ctx.grid, ctx.brain
	local body = brain.body
	local leader = b.leader
	local lchar = leader.Character
	local lhrp = lchar and lchar:FindFirstChild("HumanoidRootPart") :: BasePart?
	local lhum = lchar and lchar:FindFirstChildOfClass("Humanoid")
	local lalive = lhum ~= nil and lhum.Health > 0
	local lhidden = lchar ~= nil and lchar:GetAttribute("Hidden") ~= nil
	local lx, lz = if lhrp then lhrp.Position.X else b.x, if lhrp then lhrp.Position.Z else b.z

	-- senses: sight (a clear line, in front of it or very close) and hearing (its running footsteps)
	local pd = dist(b.x, b.z, body.x, body.z)
	local look = b.hrp.CFrame.LookVector
	local facing = ((body.x - b.x) * look.X + (body.z - b.z) * look.Z) / math.max(pd, 1e-3) > 0.2
	local sees = not b.cab and pd < 95 and (facing or pd < 14) and g:los(b.x, b.z, body.x, body.z)
	if sees and not b.seeing then
		b.reactAt = now + 0.2 + math.random() * 0.5 -- it takes a moment to register
	end
	b.seeing = sees
	if sees then
		b.px, b.pz = body.x, body.z
	end
	local noticed = sees and now >= b.reactAt
	if noticed then
		b.pacerSeenAt = now
	end
	local loud = body.speed > 14 and pd < (if g:los(b.x, b.z, body.x, body.z) then 75 else 42)
	if loud and not noticed and now - b.heardAt > 8 and now - b.pacerSeenAt > 6 then
		b.heardAt = now
		self:say(b, "hear")
	end

	-- in a closet: wait until it's been quiet a while and it's far
	if b.state == "hidden" then
		if now - b.hideSince > 4 and now - math.max(b.pacerSeenAt, b.heardAt) > b.hideFor and pd > 40
			and brain.state ~= "chase" and brain.state ~= "check" then
			leaveCloset(self, b)
			b.state = "regroup"
			self:say(b, "leave")
		elseif math.random() < 0.01 then
			self:say(b, "hidden")
		end
		return
	end

	-- danger
	local danger = now - b.pacerSeenAt < 3 or (now - b.heardAt < 2 and pd < 30)
	if danger and b.state ~= "flee" and b.state ~= "hide" and b.state ~= "distract" then
		local chasingLeader = brain.focus == leader.UserId and brain.state == "chase"
		if b.persona == "brave" and chasingLeader and pd < 45 and now >= b.distractAt and lalive then
			b.state = "distract"
			b.distractAt = now + 35
			b.distractUntil = now + 4
			self:say(b, "distract", true)
		else
			if noticed then
				local d = direction(b, body.x, body.z)
				if math.random() < 0.5 then
					self:say(b, "spotDir", true, d)
				else
					self:say(b, "spot", true)
				end
			else
				self:say(b, "near", true)
			end
			local cab = if pd > (if b.persona == "scared" then 20 else 30) then self:closetFor(b, 45) else nil
			if cab then
				b.state = "hide"
				b.cab0 = cab
				local fx, fz = g:centerIdx(cab.data.front)
				self:go(b, fx, fz, true)
				if math.random() < 0.5 then
					self:say(b, "hide", true)
				end
			else
				b.state = "flee"
				b.fleeAt = 0
			end
		end
	end

	if b.state == "distract" then
		-- run at it, shouting, so it turns round; then run
		ctx.noise(b.x, b.z, 110, b.id, "shout")
		if now > b.distractUntil or brain.focus == b.id or pd < 14 then
			b.state = "flee"
			b.fleeAt = 0
		else
			self:go(b, body.x + (b.x - body.x) * 0.4, body.z + (b.z - body.z) * 0.4, true)
		end
		return
	end
	if b.state == "hide" then
		local cab = b.cab0
		if not cab or cab.occupant or pd < 10 then
			b.state = "flee"
			b.fleeAt = 0
		else
			local fx, fz = g:centerIdx(cab.data.front)
			if dist(b.x, b.z, fx, fz) < 3 then
				hideIn(self, b, cab)
			else
				self:go(b, fx, fz, true)
			end
		end
		return
	end
	if b.state == "flee" then
		if now - b.pacerSeenAt > 6 and now - b.heardAt > 4 and pd > 45 then
			b.state = "regroup"
		elseif now >= (b.fleeAt or 0) or not b.path then
			b.fleeAt = now + 1.4
			-- a closet on the way, if it's well behind
			local cab = if pd > 22 then self:closetFor(b, 25) else nil
			if cab then
				b.state = "hide"
				b.cab0 = cab
			else
				local fx, fz = self:fleeSpot(b)
				if fx then
					self:go(b, fx :: number, fz :: number, true)
				end
			end
		end
		return
	end

	-- the leader's in a closet: hide nearby if it's about, otherwise keep watch close by
	if lhidden then
		if pd < 80 and b.state ~= "hide" then
			local cab = self:closetFor(b, 40)
			if cab then
				b.state = "hide"
				b.cab0 = cab
				self:say(b, "okHide")
				return
			end
		end
	end

	-- the flashlight: on in the dark (a dead patch or a blackout), off when it's bright
	local i = g:idxAt(b.x, b.z)
	local room = ctx.data.rooms[g:roomOf(i)]
	local dark = self.blackout or (room and room.dark)
	if dark ~= b.lightWant then
		b.lightWant = dark
		b.lightAt = now + 0.4 + math.random() * 1.2
		if dark and not self.blackout and now - b.darkSaid > 60 and math.random() < 0.5 then
			b.darkSaid = now
			self:say(b, "dark")
		end
	end
	if now >= b.lightAt then
		setLight(b, b.lightWant)
	end

	-- calm: follow the leader (or wait, or look around)
	if b.mode == "wait" and now > b.waitUntil then
		b.mode = "follow"
	end
	if b.mode == "explore" and now > b.exploreUntil then
		b.mode = "follow"
		self:say(b, "regroup")
	end
	local ld = dist(b.x, b.z, lx, lz)
	if not lalive or b.mode == "wait" then
		if not b.path then
			b.idleSince = math.min(b.idleSince, now)
		end
		if b.path and dist(b.x, b.z, b.goalX, b.goalZ) < 3 then
			self:stop(b)
		end
		return
	end
	if b.mode == "explore" then
		if not b.path then
			local x, z = self:spotNear(b.x, b.z, 16, 50)
			self:go(b, x, z, false)
		end
		return
	end
	if b.state == "regroup" and ld < 12 then
		b.state = "follow"
	end
	if b.state == "regroup" and ld > 40 and math.random() < 0.05 then
		self:say(b, "regroup")
	end
	-- where to stand: a few steps behind and to one side of the leader
	local llook = if lhrp then lhrp.CFrame.LookVector else Vector3.new(0, 0, -1)
	local side = Vector3.new(-llook.Z, 0, llook.X)
	local wantX = lx - llook.X * 6 + side.X * b.offset * 4
	local wantZ = lz - llook.Z * 6 + side.Z * b.offset * 4
	local cx, cz = g:cellOf(wantX, wantZ)
	if not g:walkable(cx, cz) or not g:los(lx, lz, wantX, wantZ) then
		wantX, wantZ = lx, lz
	end
	local far = if b.persona == "brave" then 16 elseif b.persona == "scared" then 8 else 11
	if ld > far then
		self:go(b, wantX, wantZ, ld > 34)
		b.idleSince = now
	elseif b.path and ld < far * 0.6 then
		self:stop(b)
	end
	if not b.path then
		-- standing about: now and then a look round the next room, a remark, a closet worth remembering
		if now - b.idleSince > 7 and (b.persona == "brave" or b.persona == "smart") and math.random() < 0.08 then
			local x, z = self:spotNear(lx, lz, 10, 26)
			self:go(b, x, z, false)
			b.idleSince = now
		elseif math.random() < 0.02 then
			b.hrp.CFrame *= CFrame.Angles(0, (math.random() - 0.5) * 2.4, 0)
		end
	end
	if now >= b.closetAt then
		for _, cab in ctx.cabinets do
			local fx, fz = g:centerIdx(cab.data.front)
			if not b.mentioned[cab] and dist(b.x, b.z, fx, fz) < 9 and g:los(b.x, b.z, fx, fz) then
				b.mentioned[cab] = true
				if math.random() < 0.3 then
					b.closetAt = now + 50
					emote(b, "point")
					self:say(b, "closet")
				end
				break
			end
		end
	end
	if b.persona == "smart" and now >= b.tipAt then
		b.tipAt = now + 120 + math.random() * 120
		self:say(b, "tips")
	elseif now - b.pacerSeenAt > 30 and math.random() < 0.004 then
		self:say(b, "idle")
	end
end

-- ------------------------------------------------------------------------------------------------ every frame
function Bots.update(self: any, dt: number)
	local ctx = self.ctx
	local now = os.clock()
	local C = ctx.C
	local blackout = RS:GetAttribute("Blackout") == true
	if blackout ~= self.blackout then
		self.blackout = blackout
		if blackout then
			local b = self.list[math.random(1, math.max(1, #self.list))]
			if b and b.alive and not b.cab then
				self:say(b, "blackout", true)
			end
		end
	end
	for _, b in self.list do
		if not b.alive or b.gone then
			continue
		end
		local p = b.hrp.Position
		local v = b.hrp.AssemblyLinearVelocity
		local x, z = ctx.clamp(p.X, p.Z)
		b.x, b.z = x, z
		local t = b.target
		t.x, t.z, t.vx, t.vz = x, z, v.X, v.Z
		t.alive = b.alive and not b.dying
		local s = math.sqrt(v.X * v.X + v.Z * v.Z)
		if not b.cab and not b.dying then
			if s > 3 and now >= b.stepAt and b.hum.FloorMaterial ~= Enum.Material.Air then
				local sprint = s > (C.WALK + C.SPRINT) / 2
				b.stepAt = now + (if sprint then 0.3 else 0.48)
				ctx.noise(x, z, if sprint then C.NOISE.sprint else C.NOISE.walk, b.id, if sprint then "sprint" else "walk")
			end
			if b.vy < -24 and v.Y > -4 then
				ctx.noise(x, z, C.NOISE.land, b.id, "land")
			end
			t.moving = if s > 17 then "sprint" elseif s > 3 then "walk" else "still"
			self:move(b, dt)
		end
		b.vy = v.Y
		if now >= b.thinkAt and not b.dying then
			b.thinkAt = now + 0.15 + math.random() * 0.06
			self:think(b)
		end
	end
end

-- ------------------------------------------------------------------------------------------------ the Pacer and you
function Bots.onEvent(self: any, e: any)
	local body = self.ctx.brain.body
	if e.kind == "click" then
		-- "if you hear a click and the footsteps stop, it's already looking for you"
		for _, b in self.list do
			if b.alive and dist(b.x, b.z, body.x, body.z) < 60 then
				b.heardAt = os.clock()
				self:say(b, "click", true)
				break
			end
		end
	elseif e.kind == "kill" and type(e.id) == "number" and e.id > 0 then
		for _, b in self.list do
			if b.alive and b.leader.UserId == e.id then
				task.delay(0.8 + math.random(), function()
					self:say(b, "leaderDied", true)
				end)
			end
		end
	end
end

function Bots.caught(self: any, id: number)
	local b = self.byId[id]
	if not b or b.dying then
		return
	end
	local ctx = self.ctx
	b.dying = true
	b.target.alive = false
	self:say(b, "caught", true)
	if b.cab then
		local cab = b.cab
		b.cab = nil
		b.target.hidden = nil
		task.delay(ctx.C.KILL_TIME, function()
			cab.occupant = nil
			cab.prompt.Enabled = true
			ctx.swing(cab, 0, 0.6)
		end)
	end
	self:stop(b)
	local body = ctx.brain.body
	local fx, fz = -math.sin(body.look), -math.cos(body.look)
	b.hrp.Anchored = true
	task.spawn(function()
		-- lifted off the ground in front of it, face to face with the bulb
		local from = b.hrp.CFrame
		local front = Vector3.new(body.x + fx * 2.4, 0, body.z + fz * 2.4)
		local to = CFrame.lookAt(front + Vector3.new(0, 5.2, 0), Vector3.new(body.x, 6.6, body.z))
		local t0 = os.clock()
		while os.clock() - t0 < 1.3 and not b.gone do
			local f = (os.clock() - t0) / 1.3
			b.hrp.CFrame = from:Lerp(to, 1 - (1 - f) ^ 3)
			RunService.Heartbeat:Wait()
		end
		task.wait(math.max(0, ctx.C.KILL_TIME - 1.5))
		if b.gone then
			return
		end
		b.hrp.Anchored = false
		b.hum.Health = 0
		local leader, persona, name = b.leader, b.persona, { b.name, b.display }
		task.wait(4)
		if not b.gone then
			self:remove(b)
		end
		-- back a minute later, near whoever brought it
		task.wait(40 + math.random() * 30)
		if leader.Parent and #self.list < MAX_TOTAL then
			local char = leader.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			while leader.Parent and not (hum and hum.Health > 0) do
				task.wait(2)
				char = leader.Character
				hum = char and char:FindFirstChildOfClass("Humanoid")
			end
			if leader.Parent then
				self:spawnOne(leader, persona, name, true)
			end
		end
	end)
end

-- what you say in chat, to your bots
function Bots.heard(self: any, player: Player, text: string)
	local t = text:lower()
	local now = os.clock()
	local mine = {}
	for _, b in self.list do
		if b.leader == player and b.alive and not b.dying then
			table.insert(mine, b)
		end
	end
	if #mine == 0 then
		return
	end
	local function each(fn: (any) -> ())
		for k, b in mine do
			task.delay((k - 1) * (0.6 + math.random() * 0.8), function()
				fn(b)
			end)
		end
	end
	if t:find("follow") or t:find("come") or t:find("this way") or t:find("lets go") then
		each(function(b)
			b.mode = "follow"
			self:say(b, "okFollow", true)
		end)
	elseif t:find("wait") or t:find("stay") or t:find("stop") then
		each(function(b)
			b.mode = "wait"
			b.waitUntil = now + 60
			self:stop(b)
			self:say(b, "okWait", true)
		end)
	elseif t:find("hide") then
		each(function(b)
			local cab = self:closetFor(b, 60)
			if cab and b.state ~= "hidden" then
				b.state = "hide"
				b.cab0 = cab
			end
			self:say(b, "okHide", true)
		end)
	elseif t:find("look around") or t:find("explore") or t:find("split") or t:find("search") then
		each(function(b)
			b.mode = "explore"
			b.exploreUntil = now + 45
			self:say(b, "okExplore", true)
		end)
	elseif t:find("where") and (t:find("it") or t:find("pacer") or t:find("monster")) then
		local b = mine[1]
		if now - b.pacerSeenAt < 30 then
			self:say(b, "where", true, direction(b, b.px, b.pz))
		else
			b.lastLine = ""
			self:say(b, "where", true, "idk")
		end
	elseif t:match("^%s*h[ie]") or t:find("hello") or t:find("hey") or t:find("^yo") then
		local b = mine[math.random(1, #mine)]
		emote(b, "wave")
		self:say(b, "greet", true)
	end
end

return Bots
