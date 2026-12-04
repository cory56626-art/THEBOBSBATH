-- Runs the real client script (LarryClientCheck, built by build_place.py --test) inside a test server, against the
-- real game rules, with stand-ins for the things only a real player has: the local player, the remotes, the frame
-- loop and input. Then it plays through v3 (helpers, the computer tabs, the pantry and carrying, the pot, the
-- calendar and every month, the birthday party, starving, exploding, adopting, saving) and reports any client error.
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SS = game:GetService("ServerStorage")
local CollectionService = game:GetService("CollectionService")

local fails, warnings = 0, {}
local function log(...)
	print(...)
end
local function check(cond, what)
	if not cond then
		fails += 1
		log("FAIL: " .. what)
	end
	return cond
end

-- tiny signals
local function signal()
	local s = { fns = {} }
	function s:Connect(fn)
		table.insert(self.fns, fn)
		return { Disconnect = function() end, Connected = true }
	end
	function s:Once(fn)
		return self:Connect(fn)
	end
	function s:Fire(...)
		for _, fn in table.clone(self.fns) do
			local ok, err = pcall(fn, ...)
			if not ok then
				check(false, "client handler: " .. tostring(err))
			end
		end
	end
	return s
end

-- the game, as in test_game.luau
local G = require(SSS.LarryGame)
G.instantCook = true
local remotes = { kids = {} }
local fired = {}
local function remote(name)
	local r = { Name = name, OnClientEvent = signal() }
	function r:FireServer(...)
		table.insert(fired, name)
	end
	return r
end
function remotes:WaitForChild(n)
	self.kids[n] = self.kids[n] or remote(n)
	return self.kids[n]
end
local fxCount = {}
G.fx = function(kind, ...)
	fxCount[kind] = (fxCount[kind] or 0) + 1
	remotes:WaitForChild("Fx").OnClientEvent:Fire(kind, ...)
end
G.tell = function(_player, kind, ...)
	remotes:WaitForChild("Tell").OnClientEvent:Fire(kind, ...)
end
G.notify = function(_player, text, sound)
	remotes:WaitForChild("Notify").OnClientEvent:Fire(text, sound)
end
local night = false
G.night = function()
	return night
end
G.init()
local L = G.L

-- the stand-in player (the server and the client both see it)
local char = Instance.new("Model")
char.Name = "Alice"
local hrp = Instance.new("Part")
hrp.Name = "HumanoidRootPart"
hrp.Anchored = true
hrp.CanCollide = false
hrp.Size = Vector3.new(2, 2, 1)
hrp.Parent = char
local hand = hrp:Clone()
hand.Name = "RightHand"
hand.Size = Vector3.new(1, 1, 1)
hand.Parent = char
char.PrimaryPart = hrp
char.Parent = workspace
local pgui = Instance.new("Folder")
pgui.Name = "PlayerGui"
pgui.Parent = SS
local alice = { UserId = 1, Name = "Alice", DisplayName = "Alice", Character = char, attrs = {}, sig = {} }
function alice:SetAttribute(k, v)
	local old = self.attrs[k]
	self.attrs[k] = v
	if old ~= v and self.sig[k] then
		self.sig[k]:Fire()
	end
end
function alice:GetAttribute(k)
	return self.attrs[k]
end
function alice:GetAttributeChangedSignal(k)
	self.sig[k] = self.sig[k] or signal()
	return self.sig[k]
end
function alice:WaitForChild(n)
	return if n == "PlayerGui" then pgui else nil
end
local function moveTo(pos)
	hrp.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
	hand.CFrame = hrp.CFrame * CFrame.new(1.5, -0.5, 0)
end
moveTo(Vector3.new(0, 0, 10))
G.addPlayer(alice)
local P = G.players[alice]

-- stand-in services for the client
local renderStepped, heartbeat, binds = signal(), signal(), {}
local fakeRun = { RenderStepped = renderStepped, Heartbeat = heartbeat, Stepped = signal() }
function fakeRun:BindToRenderStep(name, _prio, fn)
	binds[name] = fn
end
local inputBegan, inputEnded = signal(), signal()
local mouseAt = Vector2.new(400, 300)
local fakeUIS = { InputBegan = inputBegan, InputEnded = inputEnded, TouchEnabled = true }
function fakeUIS:GetMouseLocation()
	return mouseAt
end
local function tapOn(pos: Vector3)
	local v = workspace.CurrentCamera:WorldToViewportPoint(pos)
	mouseAt = Vector2.new(v.X, v.Y)
	inputBegan:Fire({ UserInputType = Enum.UserInputType.MouseButton1, Position = Vector3.new(v.X, v.Y, 0) }, false)
end
local fakeRS = {}
function fakeRS:WaitForChild(n)
	return if n == "LarryRemotes" then remotes else RS:WaitForChild(n)
end
local fakePlayers = { LocalPlayer = alice }
local fakeGame = {}
function fakeGame:GetService(n)
	if n == "Players" then
		return fakePlayers
	elseif n == "RunService" then
		return fakeRun
	elseif n == "UserInputService" then
		return fakeUIS
	elseif n == "ReplicatedStorage" then
		return fakeRS
	end
	return game:GetService(n)
end
if not workspace.CurrentCamera then
	local cam = Instance.new("Camera")
	cam.Parent = workspace
	workspace.CurrentCamera = cam
end
workspace.CurrentCamera.CFrame = CFrame.lookAt(Vector3.new(0, 30, 40), Vector3.new(0, 0, 0))
_G.LARRY_TEST = {}

local clientFn = require(SS.LarryClientCheck)
local env = setmetatable({ game = fakeGame, warn = function(...)
	local parts = {}
	for i = 1, select("#", ...) do
		parts[i] = tostring((select(i, ...)))
	end
	table.insert(warnings, table.concat(parts, " "))
end }, { __index = getfenv(0) })
setfenv(clientFn, env)
local started = false
task.spawn(function()
	local ok, err = pcall(clientFn)
	check(ok, "client starts: " .. tostring(err))
	started = true
end)
for _ = 1, 50 do
	if started then
		break
	end
	task.wait(0.1)
end
check(started, "client finished starting (no WaitForChild hang)")
local gui = pgui:FindFirstChild("LarryHud")
check(gui ~= nil, "HUD built")

local frameN = 0
local function frames(n, serverToo)
	for _ = 1, n do
		frameN += 1
		local dt = 1 / 30
		if serverToo ~= false then
			G.step(dt)
			if frameN % 30 == 0 then
				G.second(1)
			end
		end
		for _, fn in binds do
			local ok, err = pcall(fn, dt)
			check(ok, "render bind: " .. tostring(err))
		end
		renderStepped:Fire(dt)
		heartbeat:Fire(dt)
	end
end
local function texts(): string
	local all = {}
	for _, d in gui:GetDescendants() do
		if d:IsA("TextLabel") or d:IsA("TextButton") then
			-- only what's on screen: every frame up the chain has to be visible
			local shown, a = true, d
			while a and a ~= gui do
				if a:IsA("GuiObject") and not a.Visible then
					shown = false
					break
				end
				a = a.Parent
			end
			if shown then
				table.insert(all, d.Text)
			end
		end
	end
	return table.concat(all, " | ")
end

frames(60)
check(workspace:FindFirstChild("Cats") and #workspace.Cats:GetChildren() >= 1, "Larry is drawn")
check(string.find(texts(), "Tap Larry", 1, true) ~= nil, "quest panel shows the first quest")
check(workspace.GuideTrail.Marker.Transparency < 1, "quest marker shows")

-- tapping Larry goes through the input path to the Click remote
local head = workspace.Cats:FindFirstChild("Head", true)
if head then
	workspace.CurrentCamera.CFrame = CFrame.lookAt(head.Position + Vector3.new(0, 6, 12), head.Position)
	tapOn(head.Position)
end
frames(5)
check(table.find(fired, "Click") ~= nil, "tapping Larry sends a click")

-- clicking and bills
moveTo(G.larryPos() + Vector3.new(6, 0, 0))
for _ = 1, 12 do
	G.click(alice)
	frames(3)
end
local bills = 0
for _ in G.bills do
	bills += 1
end
check(bills > 0, "bills on the floor")

-- money, the computer and every tab
P.d.money = 2000000
G.syncPlayer(alice)
moveTo(G.spot("Computer"))
frames(5)
local pcApi = _G.LARRY_TEST.pc
check(pcApi ~= nil, "computer test hook")
if pcApi then
	pcApi.open()
	for _, tab in { "FOOD", "HELPERS", "UPGRADES", "STUFF", "RECIPES", "SECRETS" } do
		pcApi.tab(tab)
		frames(2)
		check(#texts() > 50, "tab " .. tab .. " has content")
	end
	pcApi.tab("HELPERS")
	check(string.find(texts(), "Grandma Ruth", 1, true) ~= nil, "helpers tab lists Grandma Ruth")
end
for _, n in { "Grandma", "MopBot", "Butler", "Grandma", "MopBot", "MopBot", "Butler", "Collar", "Bed", "MoneyPlant", "LarryCam",
	"Magnet", "CatTree", "Yarn", "Kibble", "Kibble", "Tuna", "Salmon", "Catnip", "Fish", "Milk", "Egg", "Flour", "Cheese", "MysteryMeat" } do
	G.buy(alice, n)
	frames(2)
end
if pcApi then
	pcApi.tab("UPGRADES")
	check(string.find(texts(), "★", 1, true) ~= nil, "upgrade stars")
end
check(#workspace.Helpers:GetChildren() == 3, "3 helpers drawn: " .. #workspace.Helpers:GetChildren())
-- helpers walk around and work for a while
L.bowl = 0
L.hunger = 50
for _ = 1, 3 do
	G.spawnMess("Fluff", G.spot("Rug") + Vector3.new(3, 0, 3))
end
frames(30 * 25)
local moved = 0
for _, m in workspace.Helpers:GetChildren() do
	local head = m:FindFirstChild("Head")
	if head and head.Position.Magnitude > 1 then
		moved += 1
	end
end
check(moved == 3, "helpers are placed in the room: " .. moved)

-- the pantry shows what you bought; take something and carry it
check(#workspace.PantryItems:GetChildren() >= 5, "pantry shelves: " .. #workspace.PantryItems:GetChildren())
moveTo(G.spot("PantryFront"))
local shelfKibble = workspace.PantryItems:FindFirstChild("Kibble")
if shelfKibble and shelfKibble.PrimaryPart then
	local pp = shelfKibble.PrimaryPart.Position
	workspace.CurrentCamera.CFrame = CFrame.lookAt(pp + Vector3.new(0, 1, 8), pp)
	local n0 = #fired
	tapOn(pp + Vector3.new(0, 0.3, 0))
	check(#fired > n0 and fired[#fired] == "Act", "tapping food on the pantry shelf takes it")
end
check(G.take(alice, "Kibble"), "took kibble")
frames(10)
check(string.find(texts(), "BOWL", 1, true) ~= nil, "holding hint says where it goes")
check(workspace:FindFirstChild("Kibble") ~= nil, "kibble in the hand")
moveTo(G.spot("Bowl"))
L.bowl = 0
check(G.feed(alice, "Kibble"), "poured")
frames(10)
check(workspace:FindFirstChild("Kibble") == nil, "hand is empty again")
-- the pot
local stovePos = workspace.World.Stove:GetPivot().Position
for _, ing in { "Fish", "Milk" } do
	moveTo(G.spot("PantryFront"))
	G.take(alice, ing)
	moveTo(stovePos + Vector3.new(0, 0, 4))
	frames(3)
	check(G.addToPot(alice), "into the pot: " .. ing)
	frames(5)
end
check(#workspace.PotItems:GetChildren() == 2, "2 things in the pot")
check(G.cookPot(alice), "cooked")
frames(10)
check(#workspace.PotItems:GetChildren() == 0, "pot emptied")
moveTo(G.larryPos() + Vector3.new(3, 0, 0))
local _ = P.d.inv.Milkshake and G.take(alice, "Milkshake")
frames(5)

-- the calendar and every month (decorations, banners)
for _ = 1, 50 do
	G.newDay()
	frames(4)
end
local Dt = require(RS.LarryData)
P.d.day = (Dt.CALENDAR.birthday.month - 1) * Dt.CALENDAR.daysPerMonth + (Dt.CALENDAR.birthday.day - 1) - 1
P.d.lastBirthday = -1
G.newDay()
frames(40)
check(#workspace.PartyDecor:GetChildren() > 5, "party decorations")
check(workspace:FindFirstChild("PartyHat") ~= nil, "party hat on Larry")
local cake = workspace:FindFirstChild("Cake")
check(cake and cake:FindFirstChild("CandleFlame") ~= nil, "cake candles")
if cake then
	moveTo(cake.Position)
	G.giveCake(alice)
end
local gift = CollectionService:GetTagged("Gift")[1]
if gift then
	moveTo(gift.Position)
	G.openGift(alice, gift)
end
frames(30)
G.newDay()
frames(10)
check(#workspace.PartyDecor:GetChildren() == 0, "party cleaned up")

-- every month's decorations, one by one
local decor = {}
for m = 1, 12 do
	workspace.LarryState:SetAttribute("Month", m)
	frames(2)
	decor[m] = #workspace.MonthDecor:GetChildren()
end
check(decor[12] > 10 and decor[10] >= 4 and decor[2] >= 4 and decor[5] == 0, "month decorations: " .. table.concat(decor, ","))

-- starving, exploding, adopting
L.dead = false
L.hunger = 0
L.bowl = 0
G.second(1)
frames(60, false)
check(string.find(texts(), "FEED LARRY", 1, true) ~= nil, "starving countdown shows")
G.starveNow()
G.second(1)
frames(30, false)
check(string.find(texts(), "EXPLODED", 1, true) ~= nil, "death screen")
check(string.find(texts(), "This was Larry #", 1, true) ~= nil, "death screen has the details")
check(#workspace.Urns:GetChildren() >= 1, "an urn on the shelf")
frames(30, false)
G.adopt(alice)
frames(30)
check(string.find(texts(), "EXPLODED", 1, true) == nil, "death screen closes after adopting")

-- saving, quests and every effect the server can send
G.tell(alice, "saved")
frames(5)
check(string.find(texts(), "Saving", 1, true) ~= nil, "save icon")
task.wait(1.2)
frames(2)
check(string.find(texts(), "Saved!", 1, true) ~= nil, "save icon says saved")
G.tell(alice, "quest", "Do a thing", 25)
G.tell(alice, "secret")
G.tell(alice, "basement", true)
frames(5)
G.tell(alice, "basement", false)
local at = G.larryPos()
for _, e in { { "collect", at, 5, 1 }, { "combo", 10, 50, 1 }, { "say", "hi" }, { "levelup", 3, at }, { "pet", at }, { "pour", at },
	{ "eat", at }, { "buy" }, { "clean", at }, { "scoop", at }, { "hairball", at }, { "knock", at }, { "zoomies", at }, { "hiss", at },
	{ "income" }, { "scratch" }, { "creepy", true }, { "creepy", false }, { "night", "watcher" }, { "night", "scratch" },
	{ "night", "lights" }, { "night", "outage" }, { "note", "a note" }, { "cooking", stovePos, 2 }, { "cooked", "Pancakes" },
	{ "cooked", "BurntMush" }, { "water", at }, { "fertilize", at }, { "grow", at }, { "mice", at }, { "squeak", at }, { "gerald", at },
	{ "shoo", at }, { "steal", at }, { "geraldOut", at, true }, { "doorbell", at }, { "kid", at }, { "take", at }, { "grab", at },
	{ "handover", at, 40, 1 }, { "birthday", at }, { "cake", at }, { "gift", at }, { "newmonth", 10 }, { "newday", 7 }, { "explode", at },
	{ "adopt", at } } do
	G.fx(table.unpack(e))
	frames(1, false)
end
frames(60)

-- report
check(#fired > 0, "client fired remotes")
for _, w in warnings do
	check(false, "client warned: " .. w)
end
log(("frames: %d, remotes fired: %d, warnings: %d"):format(frameN, #fired, #warnings))
log(if fails == 0 then "ALL CLIENT TESTS PASSED" else ("CLIENT FAILURES: %d"):format(fails))
