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
	local okG, errG = pcall(function()
		local g = Rig.build(f, Rig.GERALD)
		local st = Rig.defaultState()
		st.walk, st.scale = 1, 0.85
		Rig.apply(g, Rig.pose(g, CFrame.new(10, 0, 0), st))
		assert(g.p.Sweater ~= nil, "sweater")
	end)
	check(okG, "Gerald builds and poses: " .. tostring(errG))
	check(rig.p.Head.Position.Y > 2 and rig.p.Head.Position.Y < 5, "head height " .. rig.p.Head.Position.Y)
	f:Destroy()
end

-- the game
local G = require(SSS.LarryGame)
G.instantCook = true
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
check(G.owner == alice and alice.attrs.Money == 0 and P.d.inv.Kibble == 2, "new save: $0, 2 kibble")
check(alice.attrs.Quest == Data.QUESTS[1].text and alice.attrs.QuestTarget == "Larry", "first quest: tap Larry")
local function billTotal()
	local n, v = 0, 0
	for part, b in G.bills do
		n += 1
		v += b.value
	end
	return v, n
end
local function sweep()
	-- walk over every bill on the floor
	local parts = {}
	for part in G.bills do
		table.insert(parts, part)
	end
	for _, part in parts do
		if part.Parent then
			moveTo(alice, part.Position)
			G.step(1 / 30)
			G.step(1 / 30)
		end
	end
end

-- clicking drops dollar bills; you pick them up
L.action = "sit"
moveTo(alice, Vector3.new(0, 0, 22))
local got = G.click(alice)
local v0, n0 = billTotal()
check(got == 1 and alice.attrs.Money == 0 and v0 == 1 and n0 == 1, "a click drops a $1 bill (not instant money)")
local okClicks = 1
for _ = 1, 20 do
	if G.click(alice) > 0 then
		okClicks += 1
	end
end
check(okClicks == Data.CLICK.maxPerSecond, "rate limit: " .. okClicks)
check((fxLog.hiss or 0) >= 1, "spamming clicks annoys Larry (hiss)")
sweep()
check(alice.attrs.Money >= Data.CLICK.maxPerSecond and billTotal() == 0, "walking over bills picks them up: " .. tostring(alice.attrs.Money))
-- tap a bill from a distance
local tapBill = G.drop(7, Vector3.new(-20, 0, -18))
moveTo(alice, Vector3.new(25, 0, 22))
check(not G.tapBill(alice, tapBill), "too far to tap")
moveTo(alice, tapBill.Position + Vector3.new(20, 0, 20))
local m0 = alice.attrs.Money
check(G.tapBill(alice, tapBill) and alice.attrs.Money == m0 + 7, "tapping a bill collects it")
-- too many bills merge
for _ = 1, Data.BILLS.max + 10 do
	G.drop(1, Vector3.new(-10, 0, -10))
end
local vt, nt = billTotal()
check(nt <= Data.BILLS.max and vt == Data.BILLS.max + 10, "bills merge past the cap: " .. nt .. " bills, $" .. vt)
sweep()
task.wait(1.05)
P.clicks = {}
P.combo = 0
for i = 1, 26 do
	G.click(alice)
	task.wait(0.075)
end
check(billTotal() == 26 * G.clickValue(alice) + Data.CLICK.bonus[25] and (fxLog.combo or 0) >= 1, "combo 25 drops a bonus: " .. billTotal())
sweep()

check(P.d.quest >= 3, "quests advanced (tap Larry, pick up bills): quest " .. P.d.quest)

-- levels
local lv0 = L.level
local cv0 = G.clickValue(alice)
G.addXp(5000)
check(L.level > lv0 and (fxLog.levelup or 0) >= 1, "Larry levels up: " .. L.level)
check(G.clickValue(alice) > cv0 and workspace.LarryState:GetAttribute("Scale") > 1, "higher level: bigger bills, bigger Larry")

-- feeding: take food from the pantry, pour it in the bowl; Larry walks over and eats
local function hold(name)
	moveTo(alice, G.spot("PantryFront"))
	return G.take(alice, name)
end
L.bowl = 10
check(not G.feed(alice, "Kibble"), "you have to be holding the food")
check(hold("Kibble") and alice.attrs.Holding == "Kibble", "took Kibble from the pantry")
moveTo(alice, Vector3.new(-20, 0, 20))
check(not G.feed(alice, "Kibble"), "too far from the bowl")
moveTo(alice, G.spot("Bowl"))
check(G.feed(alice, "Kibble") and L.bowl == 40 and P.d.inv.Kibble == 1 and alice.attrs.Holding == "", "poured into the bowl")
check(not G.take(alice, "Salmon"), "can't take what you don't have")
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

-- the computer: food, upgrades with levels, helpers
G.give(alice, 300000)
moveTo(alice, Vector3.new(0, 0, 0))
check(not G.buy(alice, "Collar"), "you have to be at the computer")
moveTo(alice, G.spot("Computer"))
local cv0 = G.clickValue(alice)
check(G.buy(alice, "Collar") and L.tiers.Collar == 1, "Red Collar (Collar level 1)")
check(G.buy(alice, "Collar") and L.tiers.Collar == 2 and G.clickValue(alice) > cv0, "Golden Collar (level 2): bigger bills")
check(G.buy(alice, "Bed") and workspace.World.Decor:FindFirstChild("Bed"), "bed appears in the room")
check(G.buy(alice, "Tuna") and P.d.inv.Tuna == 1, "tuna in the pantry")
for _, ing in { "Fish", "Fish", "Milk", "Egg", "Egg", "Cheese", "MysteryMeat", "Catnip", "Flour", "Kibble", "Kibble" } do
	G.buy(alice, ing)
end
check(P.d.inv.Fish >= 2 and P.d.inv.MysteryMeat == 1, "ingredients bought")
for _ = 1, 3 do
	G.buy(alice, "Magnet")
end
check(L.tiers.Magnet == 3 and not G.buy(alice, "Magnet"), "Magnet maxed at level 3")

-- messes, the litter box, fertilizer
local cleanBefore = G.clean()
local mess = G.spawnMess("Hairball", Vector3.new(5, 0, 5))
check(mess ~= nil and G.clean() == cleanBefore - Data.CARE.messPenalty, "a mess lowers clean")
moveTo(alice, Vector3.new(30, 0, 30))
check(not G.cleanMess(alice, mess), "too far to clean")
moveTo(alice, Vector3.new(6, 0, 6))
local bv = billTotal()
check(G.cleanMess(alice, mess) and G.messCount() == 0, "cleaned up")
moveTo(alice, G.spot("Computer"))
G.buy(alice, "MoneyPlant")
L.litter = 60
moveTo(alice, G.spot("Litter"))
check(G.scoop(alice) and L.litter == 0 and P.d.inv.Fertilizer == 1, "litter scooped: fertilizer")
sweep()

-- helpers: hire them, then let them work
local function runStaff(n)
	for _ = 1, n do
		for _, st in G.staffDebug() do
			st.arrive = 0
			st.holdUntil = 0
		end
		G.step(0.11)
	end
end
moveTo(alice, G.spot("Computer"))
check(G.buy(alice, "Grandma") and L.staff.Grandma == 1 and workspace.Staff:FindFirstChild("Grandma"), "hired Grandma Ruth")
check(workspace.World.Decor:FindFirstChild("GrandmaChair"), "her rocking chair arrived")
L.bowl = 5
local kib = P.d.inv.Kibble or 0
runStaff(8)
check(L.bowl > 25 and (P.d.inv.Kibble or 0) < kib, "Grandma filled the bowl from the pantry: " .. L.bowl)
check(G.buy(alice, "Grandma") and L.staff.Grandma == 2, "Grandma level 2")
check(G.buy(alice, "MopBot") and workspace.Staff:FindFirstChild("MopBot"), "hired Mop-Bot")
local vmess = G.spawnMess("Fluff", G.spot("VacDock") + Vector3.new(0, 0, -6))
runStaff(10)
check(vmess and not vmess.Parent, "Mop-Bot cleaned the mess")
check(G.buy(alice, "Butler") and workspace.Staff:FindFirstChild("Butler"), "hired Sir Barnaby")
local m1 = alice.attrs.Money
moveTo(alice, Vector3.new(-20, 0, 20))
G.drop(30, Vector3.new(15, 0, -5))
runStaff(12)
check(alice.attrs.Money >= m1 + 30, "Sir Barnaby picked up a bill and handed it over: " .. alice.attrs.Money - m1)

-- money plant (fertilizer comes from your hands)
local plantAt = workspace.World.Decor.MoneyPlant:GetPivot().Position
moveTo(alice, plantAt + Vector3.new(4, 0, 0))
check(G.water(alice), "watered the money plant")
check(not G.fertilize(alice), "fertilizer has to be in your hands")
check(hold("Fertilizer"), "took the fertilizer")
moveTo(alice, plantAt + Vector3.new(4, 0, 0))
check(G.fertilize(alice) and (P.d.inv.Fertilizer or 0) == 0, "fertilized")
G.plant.nextBill = 0
local pv = billTotal()
G.second(1)
check(billTotal() > pv, "the money plant grew a bill")
sweep()

-- cooking: ingredients go in the pot, then cook
local stove = workspace.World.Stove:GetPivot().Position
check(hold("Fish"), "holding a fish")
moveTo(alice, stove + Vector3.new(0, 0, 4))
check(G.addToPot(alice) and workspace:GetAttribute("Pot") == "Fish", "fish in the pot")
check(hold("Milk"), "holding milk")
moveTo(alice, stove + Vector3.new(0, 0, 4))
G.addToPot(alice)
check(G.cookPot(alice) and P.d.inv.Milkshake == 1 and P.d.recipes.Milkshake and workspace:GetAttribute("Pot") == "", "cooked a Fish Milkshake")
check(G.cook(alice, { "Egg", "Cheese" }) and P.d.inv.BurntMush == 1, "unknown combo: Burnt Mush")
L.hunger = 30
check(hold("Milkshake"), "took the milkshake")
moveTo(alice, G.larryPos())
check(G.feed(alice, "Milkshake") and L.hunger >= 89, "fed the dish: " .. L.hunger)
local h0 = L.happy
hold("BurntMush")
moveTo(alice, G.larryPos())
G.feed(alice, "BurntMush")
check(L.happy < h0 and not P.d.inv.BurntMush, "Larry refuses Burnt Mush")

-- pet, neglect, income, catnip
L.happy = 40
L.moving = false
L.action = "sit"
L.pos = Vector3.new(0, 0, 0)
L.reactCooldown = 0
moveTo(alice, Vector3.new(4, 0, 0))
P.lastPet = -100
check(G.pet(alice) and L.happy >= 50, "petting makes him happy")
L.hunger, L.happy, L.litter = 6, 5, 100
L.lowSince = G.now() - 100
G.second(1)
check(L.creepy, "neglected Larry turns creepy")
L.hunger, L.happy, L.litter = 90, 90, 0
G.second(1)
check(not L.creepy, "cared for again: back to normal")
moveTo(alice, G.spot("Computer"))
G.buy(alice, "LarryCam")
local iv = billTotal()
G.incomeTimer = 10
G.second(1)
check(billTotal() > iv, "Larry Cam drops bills")
sweep()

-- events: mice
G.startEvent("mice")
local nm = 0
local aMouse
for m in G.mice do
	nm += 1
	aMouse = m
end
check(nm == Data.EVENTS.mice, "mouse invasion: " .. nm)
moveTo(alice, aMouse.Position + Vector3.new(0, 0, 8))
local mv = billTotal()
check(G.catchMouse(alice, aMouse) and billTotal() > mv, "tapping a mouse drops cash")
for _ = 1, 10 do
	G.step(0.1)
end
-- Larry hunts one
local target
for m in G.mice do
	target = m
	break
end
L.huntTarget = target
L.pos = G.mice[target].pos
L.moving = false
G.onFinish("pounce", L.pos)
check(not target.Parent, "Larry caught a mouse")
for m in G.mice do
	m:Destroy()
end
table.clear(G.mice)

-- events: Gerald
local gb = G.drop(20, Vector3.new(0, 0, -5))
L.bowl = 0
G.startEvent("gerald")
check(workspace.GeraldState:GetAttribute("Active"), "Gerald is in")
local g = G.debug().gerald
for _ = 1, 12 do
	g.arrive = 0
	g.moveStart = G.now() - 100
	G.step(1 / 30)
	G.step(1 / 30)
	g.hold = 0
	G.step(1 / 30)
	G.step(1 / 30)
	if g.target then
		break
	end
end
local g2 = G.debug().gerald
if g2 and g2.target then
	g2.moveStart = G.now() - 100
	g2.arrive = 0
	G.step(1 / 30)
	G.step(1 / 30)
	check(not gb.Parent and g2.loot >= 20, "Gerald stole a bill: loot " .. g2.loot)
else
	log("(Gerald went for the bowl this time)")
end
local gv = billTotal()
for _ = 1, Data.EVENTS.geraldTaps do
	P.lastShoo = 0
	G.shoo(alice)
end
check(not workspace.GeraldState:GetAttribute("Active") and billTotal() > gv, "shooed Gerald: he dropped his loot and a bonus")
sweep()

-- events: the neighbour kid and a package
G.startEvent("kid")
check(workspace:GetAttribute("Doorbell") == "kid", "doorbell: the kid")
moveTo(alice, G.spot("DoorInside"))
check(G.letIn(alice) and G.debug().kid ~= nil, "let the kid in")
local kd = G.debug().kid
kd.t0 = os.clock() - 20
G.second(1)
check(G.debug().kid.stage == "pet", "the kid pets Larry")
local kv = billTotal()
G.debug().kid.t0 = os.clock() - 10
G.second(1)
check(billTotal() > kv, "the kid paid (bills dropped)")
sweep()
G.startEvent("package")
moveTo(alice, G.spot("DoorInside"))
check(G.openPackage(alice) and workspace:GetAttribute("Doorbell") == "", "opened the package")

-- the night, the note, the key pieces, the basement
night = true
P.d.playTime = 1000
G.second(1)
local note = workspace:FindFirstChild("Note")
check(note ~= nil, "a note appears under the basement door at night")
if note then
	moveTo(alice, note.Position)
	check(G.readNote(alice) and P.d.secrets.note, "note read")
end
moveTo(alice, G.spot("Basement"))
check(G.tryDoor(alice) and not P.d.secrets.basement, "the door is still locked")
for _ = 1, 40 do
	if P.d.secrets.key1 then
		break
	end
	local hb = G.spawnMess("Hairball", Vector3.new(2, 0, 2))
	moveTo(alice, Vector3.new(2, 0, 2))
	G.cleanMess(alice, hb)
end
check(P.d.secrets.key1, "key piece 1 from a hairball")
moveTo(alice, G.spot("Couch"))
for _ = 1, 3 do
	P.lastSearch = -100
	G.search(alice)
end
check(P.d.secrets.key2, "key piece 2 from the couch")
moveTo(alice, G.spot("Computer"))
G.buy(alice, "Egg")
G.buy(alice, "MysteryMeat")
G.buy(alice, "Catnip")
moveTo(alice, stove + Vector3.new(0, 0, 4))
check(G.cook(alice, { "Catnip", "Egg", "MysteryMeat" }) and P.d.inv.MidnightStew == 1, "Midnight Stew (cooked at night)")
hold("MidnightStew")
moveTo(alice, G.larryPos())
G.feed(alice, "MidnightStew")
task.wait(2.8)
check(P.d.secrets.key3, "key piece 3 after the stew")
moveTo(alice, G.spot("Basement"))
P.lastDoor = 0
check(G.tryDoor(alice) and P.d.secrets.basement and alice.Character.HumanoidRootPart.Position.Y < -50, "the basement opens")
local base = workspace.World.Basement
moveTo(alice, base.Ledger.Position)
check(G.readLedger(alice) and P.d.secrets.ledger, "read the Larry Ledger")
local cvBefore = G.clickValue(alice)
moveTo(alice, base.AncientCollar.Position)
check(G.takeCollar(alice) and L.ancient and G.clickValue(alice) >= cvBefore * 2 - 2, "Ancient Collar: bills x2")
check(G.leaveBasement(alice) and alice.Character.HumanoidRootPart.Position.Y > -10, "back upstairs")

-- the calendar and the birthday
night = false
local d0 = P.d.day
local m0_, dom0 = Data.dateOf(d0)
G.newDay()
check(P.d.day == d0 + 1 and workspace.LarryState:GetAttribute("Day") == d0 + 1, "a new day")
local B = Data.CALENDAR.birthday
P.d.day = (B.month - 1) * Data.CALENDAR.daysPerMonth + (B.day - 1) - 1
P.d.lastBirthday = -1
G.newDay()
check(G.isBirthday() and workspace:GetAttribute("Party") and workspace:FindFirstChild("Cake"), "it's Larry's birthday: party and cake")
local nGifts = #game:GetService("CollectionService"):GetTagged("Gift")
check(nGifts >= 3, "birthday presents: " .. nGifts)
moveTo(alice, workspace.Cake.Position)
check(G.giveCake(alice) and P.d.birthdays == 1 and L.happy == 100, "Larry ate his cake (turned 1)")
local gift = game:GetService("CollectionService"):GetTagged("Gift")[1]
moveTo(alice, gift.Position)
check(G.openGift(alice, gift), "opened a present")
G.newDay()
check(not workspace:GetAttribute("Party"), "party's over the next day")
check(G.monthBonus("bills") >= 1, "month bonus")

-- starving... and exploding
L.dead = false
L.hunger = 0
L.bowl = 0
G.second(1)
check(L.starving and workspace.LarryState:GetAttribute("StarveEnd") > 0, "Larry is starving (countdown)")
G.starveNow()
G.second(1)
check(L.dead and workspace.LarryState:GetAttribute("Dead") and P.d.deaths == 1 and #P.d.urns == 1, "Larry exploded")
check(G.click(alice) == 0, "can't click an exploded Larry")
check(G.adopt(alice) and not L.dead and L.level == 1, "adopted Larry again (a kitten)")
check(workspace.LarryState:GetAttribute("Scale") < 1, "kitten-sized")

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

local kinds = {}
for k, n in fxLog do
	table.insert(kinds, k .. "=" .. n)
end
table.sort(kinds)
log("fx:", table.concat(kinds, " "))
log(if fails == 0 then "ALL LARRY TESTS PASSED" else ("FAILURES: " .. fails))
return table.concat(out, "\n")
