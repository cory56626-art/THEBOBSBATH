-- LarryGame: the rules of Raise a Larry (server).
--   * Larry has hunger, happiness and cleanliness. Feed him (food goes in his bowl), pet him, clean up after him.
--   * Clicking Larry pays $1 (more with collars; double during catnip zoomies). Combos pay bonuses.
--     Click too fast and he gets annoyed; click him while he sleeps and he's grumpy about it.
--   * Larry decides what to do on his own: eat, use the litter box, nap, groom (hairballs!), knock the plant over,
--     scratch the couch, stare out of the window, beg you for food, play with his yarn.
--   * Neglect him and something changes. He sits by the basement door. His eyes glow.
--   * Buy food, treats, collars and furniture in Larry Mart. Some furniture earns money while he's happy.
-- A "player" may be a real Player or a test stand-in table (UserId, Name, Character, Get/SetAttribute).

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local ServerStorage = game:GetService("ServerStorage")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")

local Data = require(ReplicatedStorage:WaitForChild("LarryData"))
local C = Data.CARE

local G = {}
G.players = {} :: { [any]: any }
G.owner = nil -- the player whose Larry this is (the first one in the server)
G.messes = {} :: { [BasePart]: string }
G.rand = Random.new()
G.notify = function(_player, _text: string, _sound: string?) end
G.fx = function(_kind: string, ...) end
G.tell = function(_player, _kind: string, ...) end
G.night = function(): boolean
	return false
end
-- hooks for LarryWorld (money on the floor, helpers, cooking, events, secrets)
G.onInit = {} :: { () -> () }
G.onStep = {} :: { (number, number) -> () }
G.onSecond = {} :: { (number, number) -> () }
G.onPlayerAdded = {} :: { (any) -> () }
G.drop = function(_value: number, _at: Vector3, _from: Vector3?) end -- replaced by LarryWorld: drops dollar bills
G.addXp = function(_n: number) end
G.say = function(_text: string) end

local store
pcall(function()
	store = DataStoreService:GetDataStore("RaiseALarry_v1")
end)

local state: Folder -- workspace.LarryState: everything the client needs to draw Larry
local spots: { [string]: { pos: Vector3, yaw: number } } = {}
local messFolder: Folder
local decorFolder: Folder

-- Larry himself
local L = {
	hunger = Data.START.hunger,
	happy = Data.START.happy,
	litter = Data.START.litter,
	bowl = Data.START.bowl,
	pos = Vector3.new(0, 0, 4),
	from = Vector3.new(0, 0, 4),
	to = Vector3.new(0, 0, 4),
	moving = false,
	moveStart = 0,
	speed = 7,
	action = "sit",
	actionEnd = 0,
	yaw = 0,
	queue = nil,
	creepy = false,
	lowSince = nil,
	zoomUntil = 0,
	nextLitter = 0,
	reactCooldown = 0,
	owned = {}, -- furniture placed in the room
	tiers = {} :: { [string]: number }, -- upgrade levels (Collar, Bowl, Bed, MoneyPlant, LarryCam, Magnet)
	staff = {} :: { [string]: number }, -- helpers hired and their level
}

-- an upgrade's current level (0 = not bought) and that level's settings
function G.tier(name: string): (number, any)
	local n = L.tiers[name] or 0
	local up = Data.UPGRADES[name]
	return n, if up and n > 0 then up.tiers[n] else nil
end
function G.staffLevel(name: string): number
	return L.staff[name] or 0
end
G.L = L

local function isPlayer(p): boolean
	return typeof(p) == "Instance" and p:IsA("Player")
end
G.isPlayer = isPlayer

function G.now(): number
	return workspace:GetServerTimeNow()
end

local function hrpOf(actor): BasePart?
	local char = actor and actor.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	return if hrp and hrp:IsA("BasePart") then hrp else nil
end
G.hrpOf = hrpOf

local function yawToward(from: Vector3, to: Vector3): number
	local d = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
	if d.Magnitude < 0.01 then
		return L.yaw
	end
	return math.atan2(-d.X, -d.Z)
end

local function clampWalk(p: Vector3): Vector3
	local W = Data.WALK
	return Vector3.new(math.clamp(p.X, W.minX, W.maxX), 0, math.clamp(p.Z, W.minZ, W.maxZ))
end

---------------------------------------------------------------- stats
function G.messCount(): number
	local n = 0
	for _ in G.messes do
		n += 1
	end
	return n
end

function G.clean(): number
	return math.clamp(100 - G.messCount() * C.messPenalty - L.litter * C.litterPenalty, 0, 100)
end

function G.mood(): number
	return Data.mood(L.hunger, G.clean(), L.happy)
end

function G.addHappy(n: number)
	L.happy = math.clamp(L.happy + n, 0, 100)
end

---------------------------------------------------------------- publishing Larry to clients
function G.publish()
	if not state then
		return
	end
	state:SetAttribute("Action", L.action)
	state:SetAttribute("From", L.from)
	state:SetAttribute("To", L.to)
	state:SetAttribute("Pos", L.pos)
	state:SetAttribute("Moving", L.moving)
	state:SetAttribute("MoveStart", L.moveStart)
	state:SetAttribute("Speed", L.speed)
	state:SetAttribute("Yaw", L.yaw)
	state:SetAttribute("Creepy", L.creepy)
	state:SetAttribute("ZoomUntil", L.zoomUntil)
end

function G.publishStats()
	if not state then
		return
	end
	local clean = G.clean()
	state:SetAttribute("Hunger", math.floor(L.hunger + 0.5))
	state:SetAttribute("Happy", math.floor(L.happy + 0.5))
	state:SetAttribute("Clean", math.floor(clean + 0.5))
	state:SetAttribute("Mood", math.floor(G.mood() + 0.5))
	state:SetAttribute("Bowl", math.floor(L.bowl + 0.5))
	state:SetAttribute("Litter", math.floor(L.litter + 0.5))
	local owned = {}
	for k in L.owned do
		table.insert(owned, k)
	end
	table.sort(owned)
	state:SetAttribute("Owned", table.concat(owned, ","))
	state:SetAttribute("Tiers", HttpService:JSONEncode(L.tiers))
	state:SetAttribute("Staff", HttpService:JSONEncode(L.staff))
end

---------------------------------------------------------------- moving and acting
-- where Larry is right now (he walks in straight lines between points)
function G.larryPos(t: number?): Vector3
	t = t or G.now()
	if not L.moving then
		return L.pos
	end
	local dist = (L.to - L.from).Magnitude
	if dist < 0.01 then
		return L.to
	end
	local f = math.clamp((t - L.moveStart) * L.speed / dist, 0, 1)
	return L.from:Lerp(L.to, f)
end

function G.doAction(action: string, duration: number, yaw: number?)
	L.pos = G.larryPos()
	L.from, L.to = L.pos, L.pos
	L.moving = false
	L.action = action
	L.actionEnd = G.now() + duration
	if yaw then
		L.yaw = yaw
	end
	L.queue = nil
	G.publish()
end

function G.goTo(target: Vector3, speed: number, thenAction: string, duration: number, yaw: number?)
	local t = G.now()
	local from = G.larryPos(t)
	target = Vector3.new(target.X, 0, target.Z)
	local dist = (target - from).Magnitude
	if dist < 1 then
		G.doAction(thenAction, duration, yaw)
		return
	end
	L.pos = from
	L.from, L.to = from, target
	L.moving = true
	L.moveStart = t
	L.speed = speed
	L.yaw = yawToward(from, target)
	L.action = if speed >= Data.SPEED.zoom then "zoom" elseif speed >= Data.SPEED.run then "run" else "walk"
	L.actionEnd = t + dist / speed
	L.queue = { action = thenAction, duration = duration, yaw = yaw }
	G.publish()
end

function G.spot(name: string): Vector3
	local s = spots[name]
	return if s then s.pos else Vector3.zero
end
function G.spotYaw(name: string): number
	local s = spots[name]
	return if s then s.yaw else 0
end

G.clampWalk = clampWalk
G.yawToward = yawToward

local function randomPoint(): Vector3
	local W = Data.WALK
	return Vector3.new(G.rand:NextNumber(W.minX, W.maxX), 0, G.rand:NextNumber(W.minZ, W.maxZ))
end

-- a spot a few studs in front of a player, for begging and visiting
local function nearPlayer(player): Vector3?
	local hrp = hrpOf(player)
	if not hrp then
		return nil
	end
	local p = hrp.Position
	local toLarry = Vector3.new(L.pos.X - p.X, 0, L.pos.Z - p.Z)
	toLarry = if toLarry.Magnitude > 0.1 then toLarry.Unit else Vector3.zAxis
	return clampWalk(p + toLarry * 6)
end

---------------------------------------------------------------- messes
local MESS_LOOK = {
	Hairball = { color = Color3.fromRGB(40, 38, 40), size = Vector3.new(1.0, 0.7, 1.0), n = 3 },
	Dirt = { color = Color3.fromRGB(110, 76, 50), size = Vector3.new(3.2, 0.25, 2.4), n = 5 },
	Fluff = { color = Color3.fromRGB(230, 240, 240), size = Vector3.new(0.9, 0.7, 0.9), n = 6 },
	Puddle = { color = Color3.fromRGB(120, 180, 230), size = Vector3.new(3.4, 0.06, 2.6), n = 1 },
	Litter = { color = Color3.fromRGB(214, 196, 160), size = Vector3.new(1.0, 0.45, 1.0), n = 5 },
}

function G.spawnMess(kind: string, at: Vector3): BasePart?
	if G.messCount() >= 8 then
		return nil
	end
	local look = MESS_LOOK[kind]
	if not look then
		return nil
	end
	local main = Instance.new("Part")
	main.Name = "Mess"
	main.Anchored = true
	main.CanCollide = false
	main.CanTouch = false
	main.Size = Vector3.new(math.max(look.size.X, 2), 0.3, math.max(look.size.Z, 2))
	main.Transparency = 1
	main.CFrame = CFrame.new(at.X, 0.15, at.Z)
	main:SetAttribute("Kind", kind)
	for i = 1, look.n do
		local bit = Instance.new("Part")
		bit.Name = kind
		bit.Anchored = true
		bit.CanCollide = false
		bit.CanTouch = false
		bit.Color = look.color
		bit.Material = if kind == "Puddle" then Enum.Material.Glass else Enum.Material.Fabric
		bit.Transparency = if kind == "Puddle" then 0.35 else 0
		local scale = if look.n == 1 then 1 else G.rand:NextNumber(0.5, 1)
		bit.Size = look.size * scale
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = bit
		local off = if look.n == 1 then Vector3.zero else Vector3.new(G.rand:NextNumber(-1, 1), 0, G.rand:NextNumber(-1, 1))
		bit.CFrame = CFrame.new(at.X + off.X, bit.Size.Y / 2 + 0.02, at.Z + off.Z) * CFrame.Angles(0, G.rand:NextNumber(0, 6), 0)
		bit.Parent = main
	end
	CollectionService:AddTag(main, "Mess")
	main.Parent = messFolder
	G.messes[main] = kind
	G.publishStats()
	return main
end

function G.cleanMess(player, mess: Instance): boolean
	local kind = G.messes[mess :: BasePart]
	local hrp = hrpOf(player)
	local P = G.players[player]
	if not kind or not hrp or not P then
		return false
	end
	if (hrp.Position - (mess :: BasePart).Position).Magnitude > 18 then
		return false
	end
	local at = (mess :: BasePart).Position
	G.messes[mess :: BasePart] = nil
	G.fx("clean", at)
	mess:Destroy()
	G.drop(C.cleanPay, at, at)
	G.addHappy(2)
	G.addXp(Data.LEVEL.xp.clean)
	if G.onCleaned then
		G.onCleaned(player, kind, at)
	end
	G.publishStats()
	return true
end

function G.scoop(player): boolean
	local hrp = hrpOf(player)
	if not hrp or not G.players[player] or (hrp.Position - G.spot("Litter")).Magnitude > 18 or L.litter < 15 then
		return false
	end
	L.litter = 0
	for m, kind in G.messes do
		if kind == "Litter" then
			G.messes[m] = nil
			m:Destroy()
		end
	end
	G.fx("scoop", G.spot("Litter"))
	if G.quest then
		G.quest(player, "scoop", 1)
	end
	G.drop(C.scoopPay, G.spot("Litter") + Vector3.new(-4, 0, -3), G.spot("Litter"))
	G.addXp(Data.LEVEL.xp.scoop)
	-- the litter makes fertilizer for the money plant
	local P = G.players[player]
	if P and L.owned.MoneyPlant then
		P.d.inv.Fertilizer = (P.d.inv.Fertilizer or 0) + 1
		G.notify(player, "+1 Litter Fertilizer. The Money Plant will love it. Somehow.", "Meow")
		G.syncPlayer(player)
	end
	G.publishStats()
	return true
end

---------------------------------------------------------------- what Larry does next
local function pick(weights: { { any } }): string
	local total = 0
	for _, w in weights do
		total += w[2]
	end
	local r = G.rand:NextNumber(0, total)
	for _, w in weights do
		r -= w[2]
		if r <= 0 then
			return w[1]
		end
	end
	return weights[1][1]
end

function G.choose()
	if L.dead then
		return
	end
	if L.starving then
		-- starving: he'll run to any food; otherwise he just sits there, swelling up
		if L.bowl > 3 then
			G.goTo(G.spot("Bowl"), Data.SPEED.run, "eat", 8, G.spotYaw("Bowl"))
		else
			G.doAction("starving", 3)
		end
		return
	end
	local t = G.now()
	local pos = G.larryPos(t)
	L.pos = pos
	if L.creepy then
		G.goTo(G.spot("Basement"), Data.SPEED.walk * 0.6, "creepy", 30, G.spotYaw("Basement"))
		return
	end
	if L.zoomUntil > t then
		G.goTo(randomPoint(), Data.SPEED.zoom, "zoompause", 0.35)
		return
	end
	if L.hunger < 78 and L.bowl > 3 then
		G.goTo(G.spot("Bowl"), if L.hunger < 35 then Data.SPEED.run else Data.SPEED.walk, "eat", 8, G.spotYaw("Bowl"))
		return
	end
	-- mice to hunt, a rival to hiss at, a robot to ride...
	if G.extraChoice and G.extraChoice(t, pos) then
		return
	end
	if t >= L.nextLitter then
		L.nextLitter = t + G.rand:NextNumber(100, 170)
		G.goTo(G.spot("Litter"), Data.SPEED.walk, "litter", 4, G.spotYaw("Litter"))
		return
	end
	if L.hunger < 30 and G.owner then
		local near = nearPlayer(G.owner)
		local hrp = hrpOf(G.owner)
		if near and hrp then
			G.goTo(near, Data.SPEED.run, "demand", 4.5, yawToward(near, hrp.Position))
			return
		end
	end
	local night = G.night()
	local choice = pick({
		{ "sit", 26 },
		{ "loaf", 14 },
		{ "groom", 12 },
		{ "nap", if L.happy > 30 then 10 else 4 },
		{ "play", if L.owned.Yarn then 12 else 0 },
		{ "knock", if night then 8 else 4 },
		{ "scratch", if L.owned.ScratchPost then 6 else 5 },
		{ "window", if night then 14 else 5 },
		{ "tv", 5 },
		{ "visit", 9 },
		{ "tree", if L.owned.CatTree then 10 else 0 },
		{ "zoomies", 2 },
	})
	if choice == "sit" or choice == "loaf" or choice == "groom" then
		local p = randomPoint()
		G.goTo(p, Data.SPEED.walk, choice, G.rand:NextNumber(5, 11), G.rand:NextNumber(-math.pi, math.pi))
	elseif choice == "nap" then
		local where = if L.owned.Bed then G.spot("BedSpot") else G.spot("Rug") + Vector3.new(G.rand:NextNumber(-5, 5), 0,
			G.rand:NextNumber(-4, 4))
		G.goTo(where, Data.SPEED.walk, "sleep", G.rand:NextNumber(14, 24), G.rand:NextNumber(-math.pi, math.pi))
	elseif choice == "play" then
		G.goTo(Vector3.new(2.5, 0, 7), Data.SPEED.run, "play", 6, yawToward(Vector3.new(2.5, 0, 7), Vector3.new(4, 0, 8)))
	elseif choice == "knock" then
		local which = if G.rand:NextNumber() < 0.5 then "Plant" else "Plant2"
		G.goTo(G.spot(which), Data.SPEED.walk, "knock", 2.5, G.spotYaw(which))
		L.knockAt = which
	elseif choice == "scratch" then
		if L.owned.ScratchPost then
			G.goTo(G.spot("PostSpot"), Data.SPEED.walk, "scratch", 4, G.spotYaw("PostSpot"))
		else
			G.goTo(G.spot("Couch"), Data.SPEED.walk, "scratch", 4, G.spotYaw("Couch"))
		end
	elseif choice == "window" then
		G.goTo(G.spot("Window"), Data.SPEED.walk, "stare", G.rand:NextNumber(8, 14), G.spotYaw("Window"))
	elseif choice == "tv" then
		G.goTo(G.spot("TV"), Data.SPEED.walk, "loaf", 10, G.spotYaw("TV"))
	elseif choice == "visit" then
		local near = G.owner and nearPlayer(G.owner)
		local hrp = G.owner and hrpOf(G.owner)
		if near and hrp then
			G.goTo(near, Data.SPEED.walk, "sit", 6, yawToward(near, hrp.Position))
		else
			G.doAction("sit", 4)
		end
	elseif choice == "tree" then
		G.goTo(G.spot("TreeSpot"), Data.SPEED.walk, "perch", 14, G.spotYaw("TreeSpot"))
	elseif choice == "zoomies" then
		L.zoomUntil = t + 5
		G.fx("zoomies", pos)
		G.goTo(randomPoint(), Data.SPEED.zoom, "zoompause", 0.35)
	end
end

-- an action just finished: its consequences
local function finish(action: string)
	local pos = G.larryPos()
	if G.onFinish then
		G.onFinish(action, pos)
	end
	if action == "groom" and G.rand:NextNumber() < 0.45 then
		G.fx("hairball", pos)
		G.spawnMess("Hairball", pos + Vector3.new(G.rand:NextNumber(-2, 2), 0, -2))
	elseif action == "knock" then
		G.fx("knock", pos)
		local plant = G.spot(L.knockAt or "Plant")
		G.spawnMess("Dirt", plant + (pos - plant) * 0.4)
	elseif action == "scratch" and not L.owned.ScratchPost then
		G.spawnMess("Fluff", pos + Vector3.new(-1.5, 0, 0))
	elseif action == "litter" then
		L.litter = math.min(100, L.litter + C.litterUse)
		if L.litter >= 100 and not L.owned.AutoLitter then
			G.spawnMess("Litter", G.spot("Litter") + Vector3.new(-4, 0, -2))
		end
	elseif action == "sleep" then
		local _, bed = G.tier("Bed")
		G.addHappy(if bed then bed.nap else 6)
	elseif action == "play" then
		G.addHappy(12)
	elseif action == "perch" then
		G.addHappy(8)
	end
	G.publishStats()
end

function G.stepLarry(t: number, dt: number)
	if L.dead then
		return
	end
	if L.moving then
		if t >= L.actionEnd then
			L.pos = L.to
			L.moving = false
			local q = L.queue
			if q then
				G.doAction(q.action, q.duration, q.yaw)
			else
				G.choose()
			end
		end
		return
	end
	if L.action == "ride" and G.rideFollow then
		G.rideFollow(L)
	end
	if L.action == "eat" then
		local gain = math.min(C.eatRate * dt, L.bowl, 100 - L.hunger)
		L.hunger += gain
		L.bowl -= gain
		if L.bowl <= 0.01 or L.hunger >= 99.5 then
			L.actionEnd = math.min(L.actionEnd, t)
		end
	end
	if t >= L.actionEnd then
		local done = L.action
		finish(done)
		G.choose()
	end
end

-- interrupt whatever Larry's doing with a short reaction
G.randomPoint = randomPoint

local function react(action: string, duration: number, yaw: number?)
	if L.creepy or L.moving or L.action == "eat" then
		return false
	end
	local t = G.now()
	if t < L.reactCooldown then
		return false
	end
	L.reactCooldown = t + duration + 2
	G.doAction(action, duration, yaw)
	return true
end

---------------------------------------------------------------- players
function G.give(player, amount: number)
	local P = G.players[player]
	if not P then
		return
	end
	P.d.money = math.max(0, P.d.money + amount)
	player:SetAttribute("Money", P.d.money)
end

function G.clickValue(player): number
	local P = G.players[player]
	local v = Data.CLICK.base
	local _, collar = G.tier("Collar")
	if collar then
		v += collar.click
	end
	v *= Data.levelMult(L.level or 1) * (G.monthBonus and G.monthBonus("bills") or 1)
	if L.ancient then
		v *= 2
	end
	if L.zoomUntil > G.now() or (L.buffUntil or 0) > G.now() then
		v *= 2
	end
	local _ = P
	return math.max(1, math.floor(v + 0.5))
end

function G.syncPlayer(player)
	local P = G.players[player]
	if not P then
		return
	end
	player:SetAttribute("Money", P.d.money)
	player:SetAttribute("ClickValue", G.clickValue(player))
	player:SetAttribute("Inv", HttpService:JSONEncode(P.d.inv))
	player:SetAttribute("Clicks", P.d.clicks)
	player:SetAttribute("NoteFound", P.d.secrets.note == true)
	player:SetAttribute("Secrets", HttpService:JSONEncode(P.d.secrets))
	player:SetAttribute("Recipes", HttpService:JSONEncode(P.d.recipes))
end

local function defaultProfile()
	return { money = Data.START.money, hunger = Data.START.hunger, happy = Data.START.happy, litter = Data.START.litter,
		bowl = Data.START.bowl, inv = table.clone(Data.START.inv), owned = {}, clicks = 0, pets = 0, feeds = 0,
		messes = 0, secrets = {}, playTime = 0, last = os.time(), level = 1, xp = 0, recipes = {}, searches = 0, tiers = {},
		staff = {}, day = Data.CALENDAR.start, born = Data.CALENDAR.start, deaths = 0, urns = {}, birthdays = 0, lastBirthday = -1,
		quest = 1, qprog = 0, collected = 0 }
end

function G.loadProfile(player)
	local d = defaultProfile()
	if store and isPlayer(player) then
		local ok, saved = pcall(function()
			return store:GetAsync("u" .. player.UserId)
		end)
		if ok and type(saved) == "table" then
			for k, val in saved do
				if d[k] ~= nil and type(val) == type(d[k]) then
					d[k] = val
				end
			end
		end
	end
	return d
end

function G.saveProfile(player)
	local P = G.players[player]
	if not P or not store or not isPlayer(player) then
		return
	end
	if player == G.owner then
		P.d.hunger, P.d.happy, P.d.litter, P.d.bowl = L.hunger, L.happy, L.litter, L.bowl
		P.d.level, P.d.xp = L.level, L.xp
		P.d.messes = G.messCount()
		P.d.owned = {}
		for k in L.owned do
			P.d.owned[k] = true
		end
		P.d.tiers = table.clone(L.tiers)
		P.d.staff = table.clone(L.staff)
	end
	P.d.last = os.time()
	local copy = table.clone(P.d)
	local ok = pcall(function()
		store:SetAsync("u" .. player.UserId, copy)
	end)
	if ok and G.tell then
		G.tell(player, "saved")
	end
end

-- old saves: items that became upgrade levels and helpers
local MIGRATE = { RedCollar = { "Collar", 1 }, GoldCollar = { "Collar", 2 }, MoneyPlant = { "MoneyPlant", 1 },
	LarryCam = { "LarryCam", 1 }, MoneyMagnet = { "Magnet", 1 }, GoldenBowl = { "Bowl", 2 }, Bed = { "Bed", 1 } }
local function migrate(d)
	for old, to in MIGRATE do
		if d.owned[old] then
			d.tiers[to[1]] = math.max(d.tiers[to[1]] or 0, to[2])
		end
	end
	if d.owned.AutoFeeder then
		d.staff.Grandma = math.max(d.staff.Grandma or 0, 1)
	end
	if d.owned.RoboVac then
		d.staff.MopBot = math.max(d.staff.MopBot or 0, 1)
	end
	for _, k in { "RedCollar", "GoldCollar", "MoneyMagnet", "GoldenBowl", "AutoFeeder", "RoboVac" } do
		d.owned[k] = nil
	end
end

-- furniture that comes with upgrades and helpers
function G.syncDecor()
	if L.tiers.Bed and L.tiers.Bed > 0 then
		L.owned.Bed = true
	end
	if L.tiers.MoneyPlant and L.tiers.MoneyPlant > 0 then
		L.owned.MoneyPlant = true
	end
	if L.tiers.LarryCam and L.tiers.LarryCam > 0 then
		L.owned.LarryCam = true
	end
	if L.tiers.Bowl and L.tiers.Bowl >= 2 then
		L.owned.GoldenBowl = true
	end
	if (L.staff.Grandma or 0) > 0 then
		L.owned.GrandmaChair = true
	end
	if (L.staff.MopBot or 0) > 0 then
		L.owned.MopBotDock = true
	end
	for k in L.owned do
		G.placeDecor(k)
	end
end

function G.addPlayer(player)
	local d = G.loadProfile(player)
	G.players[player] = { d = d, clicks = {}, combo = 0, lastClick = -100, lastPet = -100, lastDoor = -100,
		joined = os.clock() }
	if not G.owner then
		G.owner = player
		-- this player's Larry moves in: his stats, his furniture (a little hungrier for the time you were away)
		local away = math.clamp(os.time() - (d.last or os.time()), 0, 1800) * 0.5
		L.hunger = math.clamp(d.hunger - away * C.hungerDecay, 10, 100)
		L.happy = math.clamp(d.happy - away * C.happyDecay, 10, 100)
		L.litter = math.clamp(d.litter + away * C.litterFill, 0, 100)
		L.bowl = d.bowl
		L.level, L.xp = d.level, d.xp
		L.ancient = d.secrets.collar == true
		migrate(d)
		L.owned = {}
		for k in d.owned do
			L.owned[k] = true
		end
		L.tiers = table.clone(d.tiers)
		L.staff = table.clone(d.staff)
		G.syncDecor()
		for _ = 1, math.min(d.messes, 4) do
			G.spawnMess(({ "Hairball", "Dirt", "Fluff" })[G.rand:NextInteger(1, 3)], randomPoint())
		end
		G.publishStats()
	end
	G.syncPlayer(player)
	for _, f in G.onPlayerAdded do
		f(player)
	end
end

function G.removePlayer(player)
	G.saveProfile(player)
	G.players[player] = nil
	if G.owner == player then
		G.owner = nil
		for other in G.players do
			G.owner = other
			break
		end
	end
end

---------------------------------------------------------------- what players do
function G.click(player): number
	local P = G.players[player]
	if not P or L.dead then
		return 0
	end
	local t = os.clock()
	-- rate limit: at most maxPerSecond clicks in any second
	local recent = 0
	for i = #P.clicks, 1, -1 do
		if t - P.clicks[i] < 1 then
			recent += 1
		else
			table.remove(P.clicks, i)
		end
	end
	if recent >= Data.CLICK.maxPerSecond then
		return 0
	end
	table.insert(P.clicks, t)
	local value = G.clickValue(player)
	P.d.clicks += 1
	local lp = G.larryPos()
	G.drop(value, lp, lp + Vector3.new(0, 3, 0))
	G.addXp(Data.LEVEL.xp.click)
	if G.quest then
		G.quest(player, "click", 1)
	end
	-- combos
	if t - P.lastClick <= Data.CLICK.comboGap then
		P.combo += 1
	else
		P.combo = 1
	end
	P.lastClick = t
	local bonus = Data.CLICK.bonus[P.combo]
	if bonus then
		G.drop(bonus, lp, lp + Vector3.new(0, 3, 0))
		G.fx("combo", P.combo, bonus, player.UserId)
	end
	player:SetAttribute("Clicks", P.d.clicks)
	-- how Larry feels about it
	if L.action == "sleep" and not L.moving then
		G.addHappy(-3)
		react("startle", 1.4, nil)
		G.notify(player, "You woke Larry up. He will remember this.", "Hiss")
	elseif recent + 1 >= Data.CLICK.annoyedAt then
		G.addHappy(-1.2)
		if react("hiss", 1.3, nil) then
			G.fx("hiss", G.larryPos())
			G.say(Data.LINES.click[G.rand:NextInteger(1, #Data.LINES.click)])
		end
	else
		G.addHappy(Data.CLICK.happy)
	end
	return value + (bonus or 0)
end

function G.pet(player): boolean
	local P = G.players[player]
	local hrp = hrpOf(player)
	local t = os.clock()
	if not P or not hrp or t - P.lastPet < C.petCooldown then
		return false
	end
	if (hrp.Position - G.larryPos()).Magnitude > 16 then
		return false
	end
	P.lastPet = t
	P.d.pets += 1
	G.addHappy((if L.creepy then C.petHappy * 2 else C.petHappy) * (if G.monthBonus then G.monthBonus("pet") else 1))
	if G.quest then
		G.quest(player, "pet", 1)
	end
	react("purr", 3.5, yawToward(G.larryPos(), hrp.Position))
	G.fx("pet", G.larryPos())
	G.addXp(Data.LEVEL.xp.pet)
	G.publishStats()
	return true
end

function G.feed(player, name: string): boolean
	local P = G.players[player]
	local item = Data.ITEMS[name]
	-- you feed what you're holding: food goes in the bowl (stand by it), treats and dishes go to Larry
	if not P or P.holding ~= name then
		return false
	end
	local hrp = hrpOf(player)
	local where = if item and item.kind == "food" then G.spot("Bowl") else G.larryPos()
	if not hrp or (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - where).Magnitude > 16 then
		G.notify(player, if item and item.kind == "food" then "Walk to Larry's bowl to pour it." else "Walk up to Larry to feed him.", "Error")
		return false
	end
	if not P or not item or (item.kind ~= "food" and item.kind ~= "treat" and item.kind ~= "dish") or (P.d.inv[name] or 0) <= 0 then
		return false
	end
	if item.refuse then
		G.notify(player, "Larry sniffs the Burnt Mush... and looks at you with deep disappointment.", "Hiss")
		G.fx("hiss", G.larryPos())
		G.say("did you cook this with your feet")
		G.addHappy(item.happy or 0)
		P.d.inv[name] -= 1
		if P.d.inv[name] <= 0 then
			P.d.inv[name] = nil
		end
		G.syncPlayer(player)
		return true
	end
	if item.kind == "dish" then
		-- home cooking goes straight into Larry (twice as good in Feast Month)
		local dm = if G.monthBonus then G.monthBonus("dish") else 1
		L.hunger = math.min(100, L.hunger + (item.food or 0) * dm)
		if item.happy and item.happy > 0 then
			G.addHappy(item.happy * (dm - 1))
		end
		G.fx("eat", G.larryPos())
		G.say(({ "CHEF'S KISS", "you made this? for me?", "5 stars", "more. MORE." })[G.rand:NextInteger(1, 4)])
		if item.buff then
			L.buffUntil = G.now() + item.buff
			G.notify(player, ("%s: bills are worth double for %ds!"):format(item.name, item.buff), "Meow")
		end
		if item.zoomies then
			L.zoomUntil = G.now() + item.zoomies * (if G.monthBonus then G.monthBonus("zoomies") else 1)
			G.fx("zoomies", G.larryPos())
			if not L.creepy then
				G.choose()
			end
		end
		if item.secret and G.onSecretDish then
			G.onSecretDish(player, item.secret)
		end
	elseif item.kind == "food" then
		if L.bowl >= 99 then
			G.notify(player, "The bowl is already full!", "Error")
			return false
		end
		local _, bowl = G.tier("Bowl")
		L.bowl = math.min(100, L.bowl + item.food * (if bowl then bowl.mult else 1))
		G.fx("pour", G.spot("Bowl"))
	else
		L.zoomUntil = G.now() + (item.zoomies or 0) * (if G.monthBonus then G.monthBonus("zoomies") else 1)
		G.fx("zoomies", G.larryPos())
		G.notify(player, "ZOOMIES! Clicks pay double!", "Meow")
		if not L.creepy then
			G.choose()
		end
	end
	if item.happy then
		G.addHappy(item.happy)
	end
	P.d.inv[name] -= 1
	if P.d.inv[name] <= 0 then
		P.d.inv[name] = nil
	end
	P.d.feeds += 1
	P.holding = nil
	player:SetAttribute("Holding", "")
	if G.quest then
		G.quest(player, "pour", 1)
	end
	G.addXp(Data.LEVEL.xp.feed)
	G.syncPlayer(player)
	G.publishStats()
	return true
end

function G.placeDecor(name: string)
	local folder = ServerStorage:FindFirstChild("Decor")
	local template = folder and folder:FindFirstChild(name)
	if template and decorFolder and not decorFolder:FindFirstChild(name) then
		template:Clone().Parent = decorFolder
	end
end

function G.buy(player, name: string): boolean
	local P = G.players[player]
	if not P then
		return false
	end
	local hrp = hrpOf(player)
	if not hrp or (hrp.Position - G.spot("Computer")).Magnitude > 18 then
		G.notify(player, "Use the computer to shop.", "Error")
		return false
	end
	local function pay(price: number): boolean
		if P.d.money < price then
			G.notify(player, ("You need %s."):format(Data.money(price)), "Error")
			return false
		end
		G.give(player, -price)
		return true
	end
	local up = Data.UPGRADES[name]
	local staff = Data.STAFF[name]
	local item = Data.ITEMS[name]
	if up then
		local n = L.tiers[name] or 0
		local nextTier = up.tiers[n + 1]
		if not nextTier then
			G.notify(player, "That's already maxed out!", "Error")
			return false
		end
		if not pay(nextTier.price) then
			return false
		end
		L.tiers[name] = n + 1
		G.syncDecor()
		G.notify(player, ("%s! %s"):format(nextTier.name, nextTier.desc), "Buy")
		if G.quest then
			if name == "Collar" then
				G.quest(player, "collar", 1)
			elseif name == "MoneyPlant" then
				G.quest(player, "plantBought", 1)
			end
		end
	elseif staff then
		local n = L.staff[name] or 0
		if n >= #staff.speed then
			G.notify(player, ("%s is already level %d!"):format(staff.name, n), "Error")
			return false
		end
		local price = if n == 0 then staff.hire else staff.upgrade[n]
		if not pay(price) then
			return false
		end
		L.staff[name] = n + 1
		G.syncDecor()
		G.notify(player, if n == 0 then ("You hired %s! %s."):format(staff.name, staff.does[1])
			else ("%s is now level %d: %s"):format(staff.name, n + 1, staff.does[n + 1]), "Buy")
		if G.quest then
			G.quest(player, if n == 0 then "hire" else "upgradeStaff", 1)
		end
		if G.onStaffChanged then
			G.onStaffChanged(name)
		end
	elseif item and item.price then
		local permanent = item.kind == "decor"
		if permanent and L.owned[name] then
			G.notify(player, "Larry already has that.", "Error")
			return false
		end
		if not pay(item.price) then
			return false
		end
		if permanent then
			L.owned[name] = true
			G.placeDecor(name)
			G.notify(player, ("Larry got a %s!"):format(item.name), "Buy")
		else
			P.d.inv[name] = (P.d.inv[name] or 0) + 1
			G.notify(player, ("+1 %s. It's in the PANTRY (kitchen shelf)."):format(item.name), "Buy")
			if G.quest and item.kind == "food" then
				G.quest(player, "buyFood", 1)
			end
		end
	else
		return false
	end
	G.fx("buy", name)
	G.syncPlayer(player)
	G.publishStats()
	if G.requestSave then
		G.requestSave(player)
	end
	return true
end

-- the basement door is locked
local DOOR_LINES = { "It's locked.", "It's locked. Something on the other side scratches back.",
	"The padlock is ice cold.", "You hear purring. Larry is right behind you.", "It's locked. You hear breathing." }
function G.tryDoor(player): boolean
	local P = G.players[player]
	local hrp = hrpOf(player)
	local t = os.clock()
	if not P or not hrp or t - P.lastDoor < 3 then
		return false
	end
	P.lastDoor = t
	local line = DOOR_LINES[G.rand:NextInteger(1, #DOOR_LINES)]
	G.notify(player, line, "Scratch")
	G.fx("scratch", hrp.Position)
	return true
end

-- the note that shows up under the basement door
function G.spawnNote()
	if workspace:FindFirstChild("Note") then
		return
	end
	local note = Instance.new("Part")
	note.Name = "Note"
	note.Anchored = true
	note.CanCollide = false
	note.Size = Vector3.new(1.2, 0.05, 0.9)
	note.Color = Color3.fromRGB(245, 240, 220)
	note.CFrame = CFrame.new(G.spot("Basement") + Vector3.new(5, 0.05, 1.2)) * CFrame.Angles(0, 0.4, 0)
	CollectionService:AddTag(note, "Note")
	note.Parent = workspace
end

function G.readNote(player): boolean
	local P = G.players[player]
	local note = workspace:FindFirstChild("Note")
	local hrp = hrpOf(player)
	if not P or not note or not hrp or (hrp.Position - note.Position).Magnitude > 16 then
		return false
	end
	P.d.secrets.note = true
	note:Destroy()
	G.syncPlayer(player)
	G.fx("note", Data.NOTE)
	return true
end

---------------------------------------------------------------- the clock
function G.step(dt: number)
	local t = G.now()
	G.stepLarry(t, dt)
	for _, f in G.onStep do
		f(t, dt)
	end
end

function G.second(dt: number)
	local t = G.now()
	-- needs drift
	local mb = G.monthBonus or function()
		return 1
	end
	if not L.dead then
		L.hunger = math.max(0, L.hunger - C.hungerDecay * dt * mb("hunger"))
		L.happy = math.max(0, L.happy - C.happyDecay * dt * (if L.owned.Yarn then C.yarnSlows else 1) * mb("happyDecay"))
	end
	if L.owned.AutoLitter then
		L.litter = math.max(0, L.litter - 2 * dt)
	else
		L.litter = math.min(100, L.litter + C.litterFill * dt)
	end
	-- neglect: something changes
	local mood = G.mood()
	if not L.creepy then
		if mood < C.creepyBelow then
			L.lowSince = L.lowSince or t
			if t - L.lowSince > C.creepyAfter then
				L.creepy = true
				G.fx("creepy", true)
				for player in G.players do
					G.notify(player, "Something is wrong with Larry...", "Drone")
				end
				G.choose()
			end
		else
			L.lowSince = nil
		end
	elseif mood > C.creepyUntil then
		L.creepy = false
		L.lowSince = nil
		G.fx("creepy", false)
		for player in G.players do
			G.notify(player, "Larry is back to normal. ...Right?", "Meow")
		end
		G.choose()
	end
	-- passive income while Larry is happy
	G.incomeTimer = (G.incomeTimer or 0) + dt
	if G.incomeTimer >= Data.INCOME_EVERY then
		G.incomeTimer = 0
		local sources = {}
		for name, item in Data.ITEMS do
			if item.income and L.owned[name] then
				table.insert(sources, { name, item.income })
			end
		end
		for _, name in { "LarryCam", "Bed" } do
			local _, tr = G.tier(name)
			if tr and tr.income then
				table.insert(sources, { name, tr.income })
			end
		end
		if #sources > 0 and mood >= Data.INCOME_MOOD and G.owner and not L.dead then
			local total = 0
			for _, src in sources do
				local model = decorFolder and decorFolder:FindFirstChild(src[1])
				local at = if model then model:GetPivot().Position else G.larryPos()
				local value = src[2] * Data.levelMult(L.level or 1)
				total += value
				G.drop(value, Vector3.new(at.X, 0, at.Z) + Vector3.new(G.rand:NextNumber(-3, 3), 0, G.rand:NextNumber(-3, 3)),
					at + Vector3.new(0, 4, 0))
			end
			G.fx("income", total)
		end
	end
	-- the night has its own events
	for player, P in G.players do
		P.d.playTime += dt
		if G.night() and not P.d.secrets.note and (P.d.playTime > 480 or P.d.clicks > 400) then
			G.spawnNote()
		end
	end
	if G.night() and G.rand:NextNumber() < dt / 70 then
		local ev = ({ "watcher", "scratch", "lights" })[G.rand:NextInteger(1, 3)]
		G.fx("night", ev)
	end
	for _, f in G.onSecond do
		f(t, dt)
	end
	G.publishStats()
end

---------------------------------------------------------------- setup
function G.init()
	state = Instance.new("Folder")
	state.Name = "LarryState"
	state.Parent = workspace
	messFolder = Instance.new("Folder")
	messFolder.Name = "Messes"
	messFolder.Parent = workspace
	local world = workspace:WaitForChild("World")
	decorFolder = Instance.new("Folder")
	decorFolder.Name = "Decor"
	decorFolder.Parent = world
	local sp = world:FindFirstChild("Spots")
	for _, s in (if sp then sp:GetChildren() else {}) do
		if s:IsA("BasePart") then
			local look = s.CFrame.LookVector
			spots[s.Name] = { pos = Vector3.new(s.Position.X, 0, s.Position.Z), yaw = math.atan2(-look.X, -look.Z) }
		end
	end
	G.spots = spots
	-- signs
	for _, p in world:GetDescendants() do
		local text = p.Name == "SignBoard" and p:FindFirstChild("Text")
		if text and p:IsA("BasePart") then
			local gui = Instance.new("SurfaceGui")
			gui.Face = Enum.NormalId.Front
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 40
			local l = Instance.new("TextLabel")
			l.BackgroundTransparency = 1
			l.Size = UDim2.fromScale(1, 1)
			local fontName = p:FindFirstChild("Font")
			local ok, font = pcall(function()
				return (Enum.Font :: any)[if fontName then fontName.Value else "GothamBlack"]
			end)
			l.Font = if ok and font then font else Enum.Font.GothamBlack
			l.TextScaled = true
			l.TextWrapped = true
			local tc = p:FindFirstChild("TextColor")
			l.TextColor3 = if tc and tc:IsA("Color3Value") then tc.Value else Color3.new(1, 1, 1)
			l.Text = text.Value
			l.Parent = gui
			gui.Parent = p
		end
	end
	L.pos = G.spot("Rug")
	L.from, L.to = L.pos, L.pos
	L.nextLitter = G.now() + 60
	L.level, L.xp = 1, 0
	G.doAction("sit", 3, 0)
	G.world = world
	G.decorFolder = decorFolder
	for _, f in G.onInit do
		f()
	end
	G.publishStats()
end

G.react = react

-- the rest of the house: money on the floor, helpers, the stove, visitors and rivals, secrets
require(script.Parent:WaitForChild("LarryWorld"))(G)
require(script.Parent:WaitForChild("LarryLife"))(G)
require(script.Parent:WaitForChild("LarryStaff"))(G)

return G
