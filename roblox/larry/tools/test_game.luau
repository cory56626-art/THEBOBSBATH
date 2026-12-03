-- In-Roblox test of Raise a Larry: compiles every script, poses Larry every way, and plays the care loop with a
-- stand-in player: clicks ($1, rate limit, combos, annoyance), feeding and eating, the shop, collars, decor, messes,
-- the litter box, petting, neglect -> creepy mode and back, passive income, catnip zoomies, the note, the door.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SS = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")

local out, fails = {}, 0
local function log(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[i] = tostring((select(i, ...)))
	end
	local line = table.concat(parts, " ")
	table.insert(out, line)
	print(line)
end
local function check(cond, what)
	if not cond then
		fails += 1
		log("FAIL: " .. what)
	end
	return cond
end

for _, m in SS:GetChildren() do
	if m:IsA("ModuleScript") then
		local ok, err = pcall(require, m)
		check(ok, "compile " .. m.Name .. ": " .. tostring(err))
	end
end
local Data = require(RS.LarryData)
local Rig = require(RS.LarryRig)
local Bank = require(RS.LarrySoundBank)
for _, n in { "Meow1", "Meow2", "Mrrp", "Purr", "Hiss", "Boop", "Combo", "Pour", "Crunch", "Cash", "Swish", "Hack", "Thud",
	"Whoosh", "Scratch", "Sting", "Tap", "Splat", "Music", "Drone" } do
	check(Bank.Regions[n] ~= nil, "sound " .. n)
end
check(Data.money(1234567) == "$1,234,567", "money format")

-- Larry poses
do
	local f = Instance.new("Folder")
	f.Parent = workspace
	local rig = Rig.build(f)
	log("Larry parts:", #rig.list)
	local ok, err = pcall(function()
		for _, variant in { {}, { walk = 1, phase = 2 }, { sit = 1 }, { loaf = 1, eyesOpen = 0 }, { arch = 1, mouth = 1, tailPuff = 1 },
			{ headDown = 1 }, { paw = 1, sit = 1 }, { squish = 0.4 }, { squish = -0.3 }, { glow = 1, slit = 1, headYaw = 3 },
			{ collar = 2 } } do
			local st = Rig.defaultState()
			for k, v in variant do
				st[k] = v
			end
			Rig.apply(rig, Rig.pose(rig, CFrame.new(0, 0, 0), st))
		end
	end)
	check(ok, "every pose works: " .. tostring(err))
	check(rig.p.Head.Position.Y > 2 and rig.p.Head.Position.Y < 5, "head height " .. rig.p.Head.Position.Y)
	f:Destroy()
end

-- the game
local G = require(SSS.LarryGame)
local notes, fxLog = {}, {}
G.notify = function(p, text)
	table.insert(notes, text)
end
G.fx = function(kind, ...)
	fxLog[kind] = (fxLog[kind] or 0) + 1
end
local night = false
G.night = function()
	return night
end
G.init()
local L = G.L
check(workspace:FindFirstChild("LarryState") ~= nil, "LarryState published")
for _, s in { "Bowl", "Litter", "BedSpot", "Window", "Rug", "Couch", "Basement", "Plant", "Plant2", "TV", "PostSpot", "TreeSpot" } do
	check(G.spots[s] ~= nil, "spot " .. s)
end

local function fake(id, name)
	local char = Instance.new("Model")
	char.Name = name
	local hrp = Instance.new("Part")
	hrp.Name = "HumanoidRootPart"
	hrp.Anchored = true
	hrp.CanCollide = false
	hrp.Size = Vector3.new(2, 2, 1)
	hrp.Parent = char
	char.PrimaryPart = hrp
	char.Parent = workspace
	local p = { UserId = id, Name = name, DisplayName = name, Character = char, attrs = {} }
	function p:SetAttribute(k, v)
		self.attrs[k] = v
	end
	function p:GetAttribute(k)
		return self.attrs[k]
	end
	return p
end
local function moveTo(p, pos)
	p.Character.HumanoidRootPart.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
end
local alice = fake(1, "Alice")
G.addPlayer(alice)
local P = G.players[alice]
check(G.owner == alice and alice.attrs.Money == 0 and P.d.inv.Kibble == 3, "new save: $0, 3 kibble")

-- clicking: $1, rate limit, combos
L.action = "sit"
local got = G.click(alice)
check(got == 1 and alice.attrs.Money == 1, "click pays $1")
local paid = 1
for _ = 1, 20 do
	paid += G.click(alice)
end
check(alice.attrs.Money == Data.CLICK.maxPerSecond, "rate limit: " .. tostring(alice.attrs.Money))
check((fxLog.hiss or 0) >= 1, "spamming clicks annoys Larry (hiss)")
task.wait(1.05)
P.clicks = {}
P.combo = 0
local before = alice.attrs.Money
for i = 1, 26 do
	G.click(alice)
	task.wait(0.075)
end
check(alice.attrs.Money == before + 26 + Data.CLICK.bonus[25] and (fxLog.combo or 0) >= 1, "combo 25 bonus: "
	.. alice.attrs.Money - before)
check(alice.attrs.Clicks == P.d.clicks and P.d.clicks >= 40, "clicks counted")

-- feeding: food into the bowl, Larry walks over and eats
L.bowl = 10
check(G.feed(alice, "Kibble") and L.bowl == 40 and P.d.inv.Kibble == 2, "kibble into the bowl")
check(not G.feed(alice, "Salmon"), "can't feed what you don't have")
L.hunger = 40
L.creepy = false
L.zoomUntil = 0
L.nextLitter = G.now() + 999
G.choose()
check(L.moving and (L.to - G.spot("Bowl")).Magnitude < 0.5 and L.queue.action == "eat", "hungry Larry heads to his bowl")
L.moveStart = G.now() - 100
L.actionEnd = 0
G.stepLarry(G.now(), 0.1)
check(L.action == "eat" and not L.moving, "Larry eats")
for _ = 1, 5 do
	G.stepLarry(G.now(), 1)
end
check(L.hunger > 70 and L.bowl < 10, "eating: hunger " .. L.hunger .. " bowl " .. L.bowl)

-- the shop
G.give(alice, 10000)
check(G.buy(alice, "RedCollar") and L.owned.RedCollar and G.clickValue(alice) == 2, "red collar: $2 a click")
check(not G.buy(alice, "RedCollar"), "can't buy it twice")
check(G.buy(alice, "GoldCollar") and G.clickValue(alice) == 5, "golden collar: $5 a click")
check(G.buy(alice, "Bed") and workspace.World.Decor:FindFirstChild("Bed"), "bed appears in the room")
check(G.buy(alice, "Tuna") and P.d.inv.Tuna == 1, "tuna in the inventory")
G.give(alice, -alice.attrs.Money)
check(not G.buy(alice, "LarryCam"), "can't afford")
G.give(alice, 10000)

-- messes and the litter box
local cleanBefore = G.clean()
local mess = G.spawnMess("Hairball", Vector3.new(5, 0, 5))
check(mess ~= nil and G.clean() == cleanBefore - Data.CARE.messPenalty, "a mess lowers clean")
moveTo(alice, Vector3.new(30, 0, 30))
check(not G.cleanMess(alice, mess), "too far to clean")
moveTo(alice, Vector3.new(6, 0, 6))
local m0 = alice.attrs.Money
check(G.cleanMess(alice, mess) and alice.attrs.Money == m0 + Data.CARE.cleanPay and G.messCount() == 0, "cleaned up")
L.litter = 60
moveTo(alice, G.spot("Litter"))
check(G.scoop(alice) and L.litter == 0, "litter scooped")

-- petting
L.happy = 40
L.moving = false
L.action = "sit"
L.pos = Vector3.new(0, 0, 0)
L.reactCooldown = 0
moveTo(alice, Vector3.new(4, 0, 0))
check(G.pet(alice) and L.happy >= 50 and L.action == "purr", "petting: happy and purring")
check(not G.pet(alice), "pet cooldown")

-- neglect: creepy mode, and back
L.hunger, L.happy, L.litter = 5, 5, 100
L.lowSince = G.now() - 100
G.second(1)
check(L.creepy and (fxLog.creepy or 0) >= 1, "neglected Larry turns creepy")
check(L.moving and (L.to - G.spot("Basement")).Magnitude < 0.5, "he goes to sit by the basement door")
L.hunger, L.happy, L.litter = 90, 90, 0
G.second(1)
check(not L.creepy, "cared for again: back to normal")

-- passive income from the Larry Cam while he's happy
G.buy(alice, "LarryCam")
local m1 = alice.attrs.Money
G.incomeTimer = 10
G.second(1)
check(alice.attrs.Money == m1 + Data.ITEMS.LarryCam.income, "Larry Cam pays")

-- catnip: zoomies and double clicks
G.buy(alice, "Catnip")
check(G.feed(alice, "Catnip") and L.zoomUntil > G.now() and G.clickValue(alice) == 10, "catnip zoomies double clicks")

-- Larry's choices always stay in the room
local bad = 0
for i = 1, 300 do
	L.creepy = false
	L.zoomUntil = if i % 10 == 0 then G.now() + 5 else 0
	L.hunger = math.random(20, 100)
	L.bowl = math.random(0, 50)
	L.nextLitter = if i % 7 == 0 then 0 else G.now() + 99
	L.owned.Yarn = i % 2 == 0
	night = i % 3 == 0
	G.choose()
	local tgt = L.to
	if math.abs(tgt.X) > 30 or math.abs(tgt.Z) > 24 then
		bad += 1
	end
	L.moveStart = G.now() - 1000
	L.actionEnd = 0
	G.stepLarry(G.now(), 0.1)
	L.actionEnd = 0
	G.stepLarry(G.now(), 0.1)
end
check(bad == 0, "300 choices, all inside the room: " .. bad .. " outside")
log("messes after 300 actions:", G.messCount(), "litter", math.floor(L.litter))

-- the night, the note, the door
night = true
P.d.playTime = 1000
G.second(1)
local note = workspace:FindFirstChild("Note")
check(note ~= nil, "a note appears under the basement door at night")
if note then
	moveTo(alice, note.Position)
	check(G.readNote(alice) and P.d.secrets.note and alice.attrs.NoteFound and (fxLog.note or 0) == 1, "note read")
end
moveTo(alice, G.spot("Basement"))
check(G.tryDoor(alice) and notes[#notes] ~= nil, "the door is locked: " .. tostring(notes[#notes]))

local kinds = {}
for k, n in fxLog do
	table.insert(kinds, k .. "=" .. n)
end
table.sort(kinds)
log("fx:", table.concat(kinds, " "))
log(if fails == 0 then "ALL LARRY TESTS PASSED" else ("FAILURES: " .. fails))
return table.concat(out, "\n")
