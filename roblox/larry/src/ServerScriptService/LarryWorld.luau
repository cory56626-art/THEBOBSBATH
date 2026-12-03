-- LarryWorld: everything around Larry (server).
--   * Money on the floor: every click, payout and reward drops dollar bills. Walk over them (or tap them) to pick
--     them up; the Money Magnet pulls them in from across the room. Rival cats steal bills you leave lying around.
--   * Larry levels up from care (bigger bills, bigger Larry).
--   * Helpers: the Auto Feeder, the Robo Vac (Larry rides it), the Money Plant (water it; litter fertilizer).
--   * The stove: three ingredients in, a dish out (if you know the recipe). Otherwise: Burnt Mush.
--   * Events every couple of minutes: mouse invasions, Gerald the rival cat, the neighbour kid, packages, blackouts.
--   * Larry talks. And the basement key, in three pieces, leads somewhere.
return function(G)
	local Players = game:GetService("Players")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local CollectionService = game:GetService("CollectionService")
	local Data = require(ReplicatedStorage:WaitForChild("LarryData"))
	local L = G.L
	local B = Data.BILLS
	local E = Data.EVENTS

	G.tell = function(_player, _kind: string, ...) end -- one player's UI moments (set by the server script)
	G.bills = {} :: { [BasePart]: { value: number, born: number } }
	G.mice = {} :: { [BasePart]: any }
	local billFolder: Folder
	local state: Instance
	local geraldState: Folder
	local stoveBusy = false

	local function flat(v: Vector3): Vector3
		return Vector3.new(v.X, 0, v.Z)
	end
	local function inRoom(v: Vector3): Vector3
		return Vector3.new(math.clamp(v.X, -29, 29), 0, math.clamp(v.Z, -23, 23))
	end
	local function near(player, pos: Vector3, range: number): boolean
		local hrp = G.hrpOf(player)
		return hrp ~= nil and (hrp.Position - pos).Magnitude <= range
	end
	local function mult(): number
		return Data.levelMult(L.level or 1) * (if L.ancient then 2 else 1)
	end

	---------------------------------------------------------------- money on the floor
	G.drop = function(value: number, at: Vector3, from: Vector3?)
		value = math.floor(value + 0.5)
		if value <= 0 or not billFolder then
			return nil
		end
		-- too many bills: the oldest one merges into this drop
		local n, oldest, oldBorn = 0, nil, math.huge
		for part, b in G.bills do
			n += 1
			if b.born < oldBorn then
				oldest, oldBorn = part, b.born
			end
		end
		if n >= B.max and oldest then
			value += G.bills[oldest].value
			G.bills[oldest] = nil
			oldest:Destroy()
		end
		local land = inRoom(at + Vector3.new(G.rand:NextNumber(-3.2, 3.2), 0, G.rand:NextNumber(-3.2, 3.2)))
		local stack = value >= 25
		local part = Instance.new("Part")
		part.Name = "Bill"
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = true
		part.Size = if stack then Vector3.new(1.5, 0.5, 0.8) else Vector3.new(1.4, 0.06, 0.7)
		part.Color = if stack then Color3.fromRGB(80, 170, 90) else Color3.fromRGB(120, 205, 120)
		part.Material = Enum.Material.SmoothPlastic
		part.CFrame = CFrame.new(land + Vector3.new(0, part.Size.Y / 2 + 0.03, 0)) * CFrame.Angles(0, G.rand:NextNumber(0, 6.28), 0)
		part:SetAttribute("Value", value)
		part:SetAttribute("From", from or (at + Vector3.new(0, 3, 0)))
		CollectionService:AddTag(part, "Bill")
		part.Parent = billFolder
		G.bills[part] = { value = value, born = os.clock() }
		return part
	end

	function G.collect(player, part: Instance): boolean
		local b = G.bills[part :: BasePart]
		if not b or not G.players[player] then
			return false
		end
		G.bills[part :: BasePart] = nil
		G.give(player, b.value)
		G.fx("collect", (part :: BasePart).Position, b.value, player.UserId)
		part:Destroy()
		return true
	end

	function G.tapBill(player, part: Instance): boolean
		if typeof(part) ~= "Instance" or not G.bills[part :: BasePart] then
			return false
		end
		if not near(player, (part :: BasePart).Position, B.tapRange) then
			return false
		end
		return G.collect(player, part)
	end

	local function pickups()
		local t = os.clock()
		for player in G.players do
			local hrp = G.hrpOf(player)
			if hrp then
				local r = if L.owned.MoneyMagnet then B.magnet else B.pickup
				for part in G.bills do
					local d = flat(part.Position - hrp.Position).Magnitude
					if d <= r and math.abs(part.Position.Y - hrp.Position.Y) < 10 then
						G.collect(player, part)
					end
				end
			end
		end
		for part, b in G.bills do
			if t - b.born > B.life then
				G.bills[part] = nil
				part:Destroy()
			end
		end
	end

	---------------------------------------------------------------- levels
	local function publishLevel()
		if state then
			state:SetAttribute("Level", L.level)
			state:SetAttribute("XP", math.floor(L.xp))
			state:SetAttribute("XPNext", Data.xpFor(L.level))
			state:SetAttribute("Scale", Data.levelScale(L.level))
			state:SetAttribute("Ancient", L.ancient == true)
		end
	end
	G.publishLevel = publishLevel

	G.addXp = function(n: number)
		L.level = L.level or 1
		L.xp = (L.xp or 0) + n
		local leveled = false
		while L.level < Data.LEVEL.max and L.xp >= Data.xpFor(L.level) do
			L.xp -= Data.xpFor(L.level)
			L.level += 1
			leveled = true
		end
		if leveled then
			G.fx("levelup", L.level, G.larryPos())
			for player in G.players do
				G.notify(player, ("LARRY LEVEL %d! Bills +15%% and he got bigger."):format(L.level), "Level")
				G.syncPlayer(player)
			end
			G.say(({ "i'm growing. this is fine.", "LEVEL UP. bow.", "i feel... bigger", "more. i need more." })[G.rand:NextInteger(1, 4)])
		end
		publishLevel()
	end

	---------------------------------------------------------------- speech
	G.say = function(text: string)
		G.fx("say", text)
	end
	local nextLine = 0
	local function chatter(t: number)
		if t < nextLine then
			return
		end
		nextLine = t + G.rand:NextNumber(22, 40)
		local pool
		if L.creepy then
			pool = Data.LINES.creepy
		elseif L.hunger < 30 then
			pool = Data.LINES.hungry
		elseif G.clean() < 45 then
			pool = Data.LINES.dirty
		elseif L.happy < 30 then
			pool = Data.LINES.sad
		elseif G.night() and G.rand:NextNumber() < 0.6 then
			pool = Data.LINES.night
		else
			pool = Data.LINES.happy
		end
		G.say(pool[G.rand:NextInteger(1, #pool)])
	end

	---------------------------------------------------------------- helpers
	-- the auto feeder pours food from the owner's inventory when the bowl runs low
	local function autoFeed()
		if not L.owned.AutoFeeder or L.bowl > 25 or not G.owner then
			return
		end
		local P = G.players[G.owner]
		if not P then
			return
		end
		for _, name in { "Kibble", "Tuna", "Salmon" } do
			if (P.d.inv[name] or 0) > 0 then
				P.d.inv[name] -= 1
				if P.d.inv[name] <= 0 then
					P.d.inv[name] = nil
				end
				L.bowl = math.min(100, L.bowl + Data.ITEMS[name].food * (if L.owned.GoldenBowl then 2 else 1))
				G.fx("pour", G.spot("Bowl"))
				G.syncPlayer(G.owner)
				return
			end
		end
	end

	-- the robo vac: drives to messes and sucks them up
	local vac = nil :: { part: BasePart, pos: Vector3, heading: number, target: BasePart?, moving: boolean }?
	local function ensureVac()
		if not L.owned.RoboVac or vac then
			return
		end
		local p = Instance.new("Part")
		p.Name = "Vac"
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(0.6, 2.8, 2.8)
		p.Color = Color3.fromRGB(45, 45, 50)
		p.Material = Enum.Material.SmoothPlastic
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		local led = Instance.new("Part")
		led.Name = "Led"
		led.Size = Vector3.new(0.3, 0.3, 0.3)
		led.Color = Color3.fromRGB(60, 200, 255)
		led.Material = Enum.Material.Neon
		led.CanCollide = false
		led.CanQuery = false
		led.Anchored = false
		led.Massless = true
		local dock = G.spot("VacDock")
		p.CFrame = CFrame.new(dock + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		led.CFrame = p.CFrame * CFrame.new(0.32, 0, -1.0)
		local w = Instance.new("WeldConstraint")
		w.Part0 = p
		w.Part1 = led
		w.Parent = led
		led.Parent = p
		p.Parent = workspace
		vac = { part = p, pos = dock, heading = 0, target = nil, moving = false }
	end
	function G.vacPos(): Vector3?
		return vac and vac.pos
	end
	local function stepVac(dt: number)
		if not vac then
			return
		end
		if vac.target and not G.messes[vac.target] then
			vac.target = nil
		end
		if not vac.target then
			local best, bestD = nil, math.huge
			for m in G.messes do
				local d = (flat(m.Position) - vac.pos).Magnitude
				if d < bestD then
					best, bestD = m, d
				end
			end
			vac.target = best
		end
		local goal = if vac.target then flat(vac.target.Position) else G.spot("VacDock")
		local to = goal - vac.pos
		local d = to.Magnitude
		vac.moving = d > 0.6
		if d < 1.6 and vac.target then
			local m = vac.target
			G.messes[m] = nil
			G.fx("clean", m.Position)
			m:Destroy()
			vac.target = nil
			G.publishStats()
		elseif vac.moving then
			local step = math.min(d, 7 * dt)
			vac.pos += to.Unit * step
			vac.heading = math.atan2(-to.X, -to.Z)
		end
		vac.part.CFrame = CFrame.new(vac.pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, vac.heading, 0)
			* CFrame.Angles(0, 0, math.pi / 2)
	end
	-- Larry riding the vac
	local rideNext = 0
	G.rideFollow = function(l)
		if not vac then
			l.actionEnd = 0
			return
		end
		l.pos = vac.pos
		l.from, l.to = vac.pos, vac.pos
		l.yaw = vac.heading
		local t = os.clock()
		if t >= rideNext then
			rideNext = t + 0.1
			G.publish()
		end
	end

	-- the money plant: water it and it grows bills (3x faster with litter fertilizer)
	local plant = { waterUntil = 0, fertUntil = 0, nextBill = 0 }
	local function plantPos(): Vector3
		local m = G.decorFolder and G.decorFolder:FindFirstChild("MoneyPlant")
		return if m then m:GetPivot().Position else Vector3.new(-29.3, 0, -15)
	end
	function G.water(player): boolean
		if not L.owned.MoneyPlant or not near(player, plantPos(), 14) then
			return false
		end
		plant.waterUntil = os.clock() + Data.PLANT.waterFor
		plant.nextBill = math.min(plant.nextBill, os.clock() + 8)
		G.fx("water", plantPos())
		state:SetAttribute("PlantWater", workspace:GetServerTimeNow() + Data.PLANT.waterFor)
		return true
	end
	function G.fertilize(player): boolean
		local P = G.players[player]
		if not P or not L.owned.MoneyPlant or (P.d.inv.Fertilizer or 0) <= 0 or not near(player, plantPos(), 14) then
			return false
		end
		P.d.inv.Fertilizer -= 1
		if P.d.inv.Fertilizer <= 0 then
			P.d.inv.Fertilizer = nil
		end
		plant.fertUntil = os.clock() + Data.PLANT.fertFor
		G.fx("fertilize", plantPos())
		state:SetAttribute("PlantFert", workspace:GetServerTimeNow() + Data.PLANT.fertFor)
		G.syncPlayer(player)
		return true
	end
	local function stepPlant()
		if not L.owned.MoneyPlant then
			return
		end
		local t = os.clock()
		if t < plant.waterUntil and t >= plant.nextBill then
			plant.nextBill = t + Data.PLANT.every / (if t < plant.fertUntil then Data.PLANT.fertilized else 1)
			local at = plantPos()
			G.drop(Data.PLANT.value * mult(), flat(at) + Vector3.new(4, 0, 0), at + Vector3.new(0, 5, 0))
			G.fx("grow", at)
		end
	end
	G.plant = plant

	---------------------------------------------------------------- the stove
	function G.cook(player, list: { string }): boolean
		local P = G.players[player]
		if not P or stoveBusy or type(list) ~= "table" or #list < 1 or #list > 3 then
			return false
		end
		local stove = G.world:FindFirstChild("Stove")
		if not stove or not near(player, stove:GetPivot().Position, 16) then
			return false
		end
		local need = {}
		for _, name in list do
			if type(name) ~= "string" or not Data.ITEMS[name] or (Data.ITEMS[name].kind ~= "ingredient" and name ~= "Catnip") then
				return false
			end
			need[name] = (need[name] or 0) + 1
		end
		for name, n in need do
			if (P.d.inv[name] or 0) < n then
				G.notify(player, ("You need %d %s."):format(n, Data.ITEMS[name].name), "Error")
				return false
			end
		end
		for name, n in need do
			P.d.inv[name] -= n
			if P.d.inv[name] <= 0 then
				P.d.inv[name] = nil
			end
		end
		G.syncPlayer(player)
		local dish = Data.RECIPES[Data.recipeKey(list)]
		if dish == "MidnightStew" and not G.night() then
			dish = "WeirdSoup"
		end
		dish = dish or "BurntMush"
		stoveBusy = true
		G.fx("cooking", stove:GetPivot().Position, 3)
		local function done()
			stoveBusy = false
			if not G.players[player] then
				return
			end
			P.d.inv[dish] = (P.d.inv[dish] or 0) + 1
			local first = not P.d.recipes[dish]
			P.d.recipes[dish] = true
			G.syncPlayer(player)
			local item = Data.ITEMS[dish]
			if dish == "BurntMush" then
				G.notify(player, "...that's Burnt Mush. Larry will NOT eat that.", "Error")
			else
				G.notify(player, ("%s %s! Tap it below to feed Larry."):format(if first then "NEW RECIPE:" else "You made", item.name), "Level")
				G.addXp(Data.LEVEL.xp.cook)
			end
			G.fx("cooked", dish, player.UserId)
		end
		if G.instantCook then
			done()
		else
			task.delay(3, done)
		end
		return true
	end

	---------------------------------------------------------------- events
	local ev = nil :: any
	local nextEvent = 0
	local function setDoorbell(kind: string)
		workspace:SetAttribute("Doorbell", kind)
		if kind ~= "" then
			G.fx("doorbell", G.spot("DoorInside"))
		end
	end

	-- mice
	local function spawnMouse(at: Vector3): BasePart
		local body = Instance.new("Part")
		body.Name = "Mouse"
		body.Size = Vector3.new(0.9, 0.7, 1.4)
		body.Color = Color3.fromRGB(140, 136, 140)
		body.Anchored = true
		body.CanCollide = false
		body.CanQuery = true
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = body
		body.CFrame = CFrame.new(at + Vector3.new(0, 0.35, 0))
		local function bit(name: string, size: Vector3, color: Color3, off: CFrame, ball: boolean)
			local p = Instance.new("Part")
			p.Name = name
			p.Size = size
			p.Color = color
			p.Anchored = false
			p.Massless = true
			p.CanCollide = false
			p.CanQuery = false
			if ball then
				p.Shape = Enum.PartType.Ball
			end
			p.CFrame = body.CFrame * off
			local w = Instance.new("WeldConstraint")
			w.Part0 = body
			w.Part1 = p
			w.Parent = p
			p.Parent = body
		end
		bit("EarL", Vector3.new(0.4, 0.4, 0.4), Color3.fromRGB(230, 170, 180), CFrame.new(-0.25, 0.35, -0.45), true)
		bit("EarR", Vector3.new(0.4, 0.4, 0.4), Color3.fromRGB(230, 170, 180), CFrame.new(0.25, 0.35, -0.45), true)
		bit("Nose", Vector3.new(0.14, 0.14, 0.14), Color3.fromRGB(240, 130, 150), CFrame.new(0, 0, -0.72), true)
		bit("Tail", Vector3.new(0.08, 0.08, 1.4), Color3.fromRGB(230, 170, 180), CFrame.new(0, -0.1, 1.3), false)
		CollectionService:AddTag(body, "Mouse")
		body.Parent = workspace
		G.mice[body] = { pos = flat(at), target = G.randomPoint(), turnAt = 0, heading = 0 }
		return body
	end
	local function removeMouse(m: BasePart)
		G.mice[m] = nil
		if m.Parent then
			m:Destroy()
		end
	end
	function G.catchMouse(player, m: Instance, byLarry: boolean?): boolean
		local M = G.mice[m :: BasePart]
		if not M then
			return false
		end
		if not byLarry and not near(player, (m :: BasePart).Position, B.tapRange) then
			return false
		end
		local at = (m :: BasePart).Position
		removeMouse(m :: BasePart)
		G.drop(E.mouseValue * mult(), flat(at), at + Vector3.new(0, 2, 0))
		G.fx("squeak", at)
		G.addXp(Data.LEVEL.xp.event / 4)
		return true
	end
	local function stepMice(t: number, dt: number)
		for m, M in G.mice do
			if not m.Parent then
				G.mice[m] = nil
				continue
			end
			if ev and ev.kind == "mice" and t > ev.ends then
				M.target = G.spot("MouseHole")
			elseif t >= M.turnAt or (M.target - M.pos).Magnitude < 1 then
				M.turnAt = t + G.rand:NextNumber(0.8, 2)
				M.target = G.randomPoint()
			end
			local to = M.target - M.pos
			local d = to.Magnitude
			if d > 0.2 then
				M.pos += to.Unit * math.min(d, 11 * dt)
				M.heading = math.atan2(-to.X, -to.Z)
			end
			if ev and ev.kind == "mice" and t > ev.ends and (M.pos - G.spot("MouseHole")).Magnitude < 2 then
				removeMouse(m)
			else
				m.CFrame = CFrame.new(M.pos + Vector3.new(0, 0.35, 0)) * CFrame.Angles(0, M.heading, 0)
			end
		end
	end

	-- Gerald, the rival cat: comes in through the window, eats Larry's food, steals your bills
	local gerald = nil :: any
	local function gPos(t: number): Vector3
		if not gerald.moving then
			return gerald.pos
		end
		local dist = (gerald.to - gerald.from).Magnitude
		local f = if dist < 0.01 then 1 else math.clamp((t - gerald.moveStart) * gerald.speed / dist, 0, 1)
		return gerald.from:Lerp(gerald.to, f)
	end
	local function gPublish()
		geraldState:SetAttribute("Active", gerald ~= nil)
		if not gerald then
			return
		end
		geraldState:SetAttribute("Action", gerald.action)
		geraldState:SetAttribute("From", gerald.from)
		geraldState:SetAttribute("To", gerald.to)
		geraldState:SetAttribute("Pos", gerald.pos)
		geraldState:SetAttribute("Moving", gerald.moving)
		geraldState:SetAttribute("MoveStart", gerald.moveStart)
		geraldState:SetAttribute("Speed", gerald.speed)
		geraldState:SetAttribute("Yaw", gerald.yaw)
		geraldState:SetAttribute("Taps", gerald.taps)
	end
	local function gGo(target: Vector3, speed: number, action: string, hold: number)
		local t = G.now()
		gerald.pos = gPos(t)
		gerald.from, gerald.to = gerald.pos, flat(target)
		gerald.moving = true
		gerald.moveStart = t
		gerald.speed = speed
		gerald.yaw = G.yawToward(gerald.pos, gerald.to)
		gerald.action = if speed > 10 then "run" else "walk"
		gerald.arrive = t + (gerald.to - gerald.from).Magnitude / speed
		gerald.next = { action = action, hold = hold }
		gPublish()
	end
	function G.startGerald()
		local sill = G.spot("WindowSill")
		gerald = { pos = sill, from = sill, to = sill, moving = false, moveStart = 0, speed = 7, yaw = math.pi, action = "sit",
			taps = 0, loot = 0, until_ = os.clock() + E.geraldStay, arrive = 0, next = nil, hold = 0, target = nil }
		G.fx("gerald", sill)
		for player in G.players do
			G.notify(player, "GERALD got in through the window! Tap him to chase him out!", "Hiss")
		end
		G.say(Data.LINES.gerald[G.rand:NextInteger(1, #Data.LINES.gerald)])
		gGo(G.spot("Window") + Vector3.new(0, 0, 3), 8, "think", 0.5)
	end
	local function geraldLeave(caught: boolean)
		local at = gPos(G.now())
		if caught then
			local bonus = 25 * mult()
			G.drop(gerald.loot + bonus, at, at + Vector3.new(0, 3, 0))
			G.fx("geraldOut", at, true)
			G.addXp(Data.LEVEL.xp.event)
			for player in G.players do
				G.notify(player, "You chased Gerald out! He dropped everything he took (and then some).", "Level")
			end
			G.say("and STAY out.")
		else
			G.fx("geraldOut", at, false)
			for player in G.players do
				G.notify(player, if gerald.loot > 0 then ("Gerald got away with %s..."):format(Data.money(gerald.loot))
					else "Gerald wandered off. Smug as ever.", "Hiss")
			end
		end
		gerald = nil
		gPublish()
	end
	function G.shoo(player): boolean
		if not gerald or not G.players[player] then
			return false
		end
		local P = G.players[player]
		local t = os.clock()
		if t - (P.lastShoo or 0) < 0.12 then
			return false
		end
		P.lastShoo = t
		gerald.taps += 1
		G.fx("shoo", gPos(G.now()))
		gPublish()
		if gerald.taps >= E.geraldTaps then
			geraldLeave(true)
		elseif gerald.taps == math.ceil(E.geraldTaps / 2) then
			-- he panics and runs somewhere else
			gGo(G.randomPoint(), 16, "think", 0.3)
		end
		return true
	end
	local function stepGerald(t: number)
		if not gerald then
			return
		end
		if os.clock() > gerald.until_ then
			geraldLeave(false)
			return
		end
		local now = G.now()
		if gerald.moving then
			if now >= gerald.arrive then
				gerald.pos = gerald.to
				gerald.moving = false
				gerald.action = gerald.next and gerald.next.action or "sit"
				gerald.hold = now + (gerald.next and gerald.next.hold or 1)
				-- arrived at a bill: it's his now
				if gerald.target and G.bills[gerald.target] then
					gerald.loot += G.bills[gerald.target].value
					G.fx("steal", gerald.target.Position)
					G.bills[gerald.target] = nil
					gerald.target:Destroy()
				end
				gerald.target = nil
				gPublish()
			end
			return
		end
		if now < gerald.hold then
			if gerald.action == "eat" then
				L.bowl = math.max(0, L.bowl - 6 * (1 / 30))
			end
			return
		end
		-- next: steal the nearest bill, or eat Larry's food
		local best, bestD = nil, math.huge
		for part in G.bills do
			local d = (flat(part.Position) - gerald.pos).Magnitude
			if d < bestD then
				best, bestD = part, d
			end
		end
		if best and G.rand:NextNumber() < 0.7 then
			gerald.target = best
			gGo(flat(best.Position), 9, "sit", 0.6)
		elseif L.bowl > 5 then
			gGo(G.spot("Bowl") + Vector3.new(-2.5, 0, 0.5), 8, "eat", 3)
		else
			gGo(G.randomPoint(), 8, "sit", 1.5)
		end
		local _ = t
	end
	function G.geraldPos(): Vector3?
		return gerald and gPos(G.now())
	end

	-- the neighbour kid: pays to pet Larry
	local kid = nil :: any
	local function spawnKid()
		local desc = Instance.new("HumanoidDescription")
		desc.HeadColor = Color3.fromRGB(230, 185, 150)
		desc.LeftArmColor = desc.HeadColor
		desc.RightArmColor = desc.HeadColor
		desc.TorsoColor = Color3.fromRGB(240, 180, 40)
		desc.LeftLegColor = Color3.fromRGB(40, 60, 120)
		desc.RightLegColor = desc.LeftLegColor
		local ok, model = pcall(function()
			return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
		end)
		if not ok or not model then
			return
		end
		model.Name = "NeighborKid"
		model:ScaleTo(0.75)
		local hum = model:FindFirstChildOfClass("Humanoid") :: Humanoid
		hum.DisplayName = "Neighbor Kid"
		hum.WalkSpeed = 10
		model:PivotTo(CFrame.new(G.spot("DoorInside") + Vector3.new(0, 3, 0)))
		model.Parent = workspace
		kid = { model = model, hum = hum, stage = "walk", t0 = os.clock() }
		G.fx("kid", G.spot("DoorInside"))
	end
	local function kidPos(): Vector3?
		local hrp = kid and kid.model:FindFirstChild("HumanoidRootPart")
		return hrp and hrp.Position
	end
	local function stepKid()
		if not kid then
			return
		end
		local t = os.clock()
		local pos = kidPos()
		if not pos or not kid.model.Parent then
			kid = nil
			return
		end
		local lp = G.larryPos()
		if kid.stage == "walk" then
			kid.hum:MoveTo(lp + (flat(pos) - lp).Unit * 4)
			if (flat(pos) - lp).Magnitude < 7 or t - kid.t0 > 9 then
				if (flat(pos) - lp).Magnitude >= 7 then
					kid.model:PivotTo(CFrame.new(lp + Vector3.new(4, 3, 0)))
				end
				kid.stage = "pet"
				kid.t0 = t
				G.react("purr", 4, G.yawToward(lp, flat(pos)))
				G.fx("pet", lp)
				G.say(({ "a tiny human. acceptable.", "pet me, small one", "purr (paid content)" })[G.rand:NextInteger(1, 3)])
			end
		elseif kid.stage == "pet" then
			if t - kid.t0 > 4 then
				G.addHappy(15)
				local pay = E.visitorPay * mult()
				for _ = 1, 3 do
					G.drop(pay / 3, lp, lp + Vector3.new(0, 4, 0))
				end
				G.addXp(Data.LEVEL.xp.event)
				for player in G.players do
					G.notify(player, "The neighbor kid paid to pet Larry! Grab the cash!", "Level")
				end
				kid.stage = "leave"
				kid.t0 = t
			end
		elseif kid.stage == "leave" then
			kid.hum:MoveTo(G.spot("DoorInside"))
			if (flat(pos) - G.spot("DoorInside")).Magnitude < 3 or t - kid.t0 > 10 then
				kid.model:Destroy()
				kid = nil
				G.fx("door", G.spot("DoorInside"))
			end
		end
	end
	function G.letIn(player): boolean
		if workspace:GetAttribute("Doorbell") ~= "kid" or kid or not near(player, G.spot("DoorInside"), 16) then
			return false
		end
		setDoorbell("")
		spawnKid()
		return true
	end

	-- packages at the door
	function G.openPackage(player): boolean
		local P = G.players[player]
		if not P or workspace:GetAttribute("Doorbell") ~= "package" or not near(player, G.spot("DoorInside"), 16) then
			return false
		end
		setDoorbell("")
		local roll = G.rand:NextInteger(1, 4)
		local text
		if roll == 1 then
			local got = {}
			for _ = 1, 3 do
				local name = Data.INGREDIENTS[G.rand:NextInteger(1, #Data.INGREDIENTS - 1)]
				P.d.inv[name] = (P.d.inv[name] or 0) + 1
				table.insert(got, Data.ITEMS[name].name)
			end
			text = "Groceries! " .. table.concat(got, ", ")
		elseif roll == 2 then
			P.d.inv.Salmon = (P.d.inv.Salmon or 0) + 2
			text = "2 Fresh Salmon! (addressed to 'LARRY')"
		elseif roll == 3 then
			P.d.inv.Catnip = (P.d.inv.Catnip or 0) + 1
			text = "Catnip. The sender is just a paw print."
		else
			G.drop(50 * mult(), G.spot("DoorInside"), G.spot("DoorInside") + Vector3.new(0, 3, 0))
			text = "Cash! A birthday card says 'happy birthday larry, love grandma larry'"
		end
		G.syncPlayer(player)
		G.notify(player, "📦 " .. text, "Buy")
		G.fx("package", G.spot("DoorInside"))
		G.addXp(Data.LEVEL.xp.event / 2)
		return true
	end

	function G.startEvent(kind: string)
		local t = os.clock()
		if kind == "mice" then
			ev = { kind = "mice", ends = t + 40 }
			for _ = 1, E.mice do
				spawnMouse(G.spot("MouseHole") + Vector3.new(G.rand:NextNumber(0, 2), 0, G.rand:NextNumber(-1, 1)))
			end
			G.fx("mice", G.spot("MouseHole"))
			for player in G.players do
				G.notify(player, "MICE! Tap them for cash (Larry's on it too).", "Meow")
			end
			G.say("DINNER IS SERVED")
		elseif kind == "gerald" then
			ev = { kind = "gerald", ends = t + E.geraldStay + 2 }
			G.startGerald()
		elseif kind == "kid" then
			ev = { kind = "kid", ends = t + 25 }
			setDoorbell("kid")
			for player in G.players do
				G.notify(player, "🔔 The neighbor kid wants to pet Larry (and pay!). Open the front door.", "Level")
			end
		elseif kind == "package" then
			ev = { kind = "package", ends = t + 60 }
			setDoorbell("package")
			for player in G.players do
				G.notify(player, "🔔 A package was delivered. It's by the front door.", "Level")
			end
		elseif kind == "outage" then
			ev = { kind = "outage", ends = t + 12 }
			G.fx("night", "outage")
			G.say("who turned off the lights")
		end
	end

	---------------------------------------------------------------- Larry's extra choices
	G.extraChoice = function(t: number, pos: Vector3): boolean
		-- hiss at Gerald
		local gp = G.geraldPos()
		if gp and (gp - pos).Magnitude < 30 and G.rand:NextNumber() < 0.8 then
			local stand = G.clampWalk(gp + (pos - gp).Unit * 4)
			G.goTo(stand, Data.SPEED.run, "hiss", 2, G.yawToward(stand, gp))
			G.fx("hiss", stand)
			return true
		end
		-- hunt mice
		local best, bestD = nil, math.huge
		for m, M in G.mice do
			local d = (M.pos - pos).Magnitude
			if d < bestD then
				best, bestD = m, d
			end
		end
		if best and G.rand:NextNumber() < 0.85 then
			L.huntTarget = best
			G.goTo(G.mice[best].pos, Data.SPEED.run, "pounce", 0.5, nil)
			return true
		end
		-- ride the robo vac
		if vac and vac.moving and L.happy > 40 and G.rand:NextNumber() < 0.12 then
			G.goTo(vac.pos, Data.SPEED.walk, "ride", G.rand:NextNumber(8, 14), vac.heading)
			G.say(({ "i am the captain now", "vroom", "this is my car" })[G.rand:NextInteger(1, 3)])
			return true
		end
		-- admire himself
		if L.owned.LarryStatue and G.rand:NextNumber() < 0.08 then
			G.goTo(G.spot("Statue"), Data.SPEED.walk, "stare", 8, G.spotYaw("Statue"))
			G.say("magnificent.")
			return true
		end
		local _ = t
		return false
	end
	G.onFinish = function(action: string, pos: Vector3)
		if action == "pounce" then
			local m = L.huntTarget
			L.huntTarget = nil
			if m and G.mice[m] and (G.mice[m].pos - pos).Magnitude < 5 then
				G.catchMouse(G.owner, m, true)
				G.say(({ "got one.", "nom", "mouse: deleted" })[G.rand:NextInteger(1, 3)])
			end
		end
	end

	---------------------------------------------------------------- secrets
	local function giveSecret(player, key: string)
		local P = G.players[player]
		if not P or P.d.secrets[key] then
			return
		end
		P.d.secrets[key] = true
		G.syncPlayer(player)
		local pieces = 0
		for _, k in Data.KEYS do
			if P.d.secrets[k] then
				pieces += 1
			end
		end
		G.tell(player, "secret", key)
		if Data.KEY_HINTS[key] then
			G.notify(player, ("🗝️ KEY PIECE %d/3! %s"):format(pieces, Data.KEY_HINTS[key]), "Level")
			if pieces == 3 then
				G.notify(player, "The key is whole. The basement door is waiting.", "Drone")
			end
		end
	end
	G.giveSecret = giveSecret

	local function hasAllKeys(P): boolean
		for _, k in Data.KEYS do
			if not P.d.secrets[k] then
				return false
			end
		end
		return true
	end

	G.onCleaned = function(player, kind: string, _at: Vector3)
		local P = G.players[player]
		if P and kind == "Hairball" and P.d.secrets.note and not P.d.secrets.key1 and G.rand:NextNumber() < 0.4 then
			giveSecret(player, "key1")
		end
	end
	G.onSecretDish = function(player, key: string)
		local P = G.players[player]
		if P and P.d.secrets.note then
			task.delay(2.5, function()
				G.fx("hairball", G.larryPos())
				giveSecret(player, key)
			end)
		end
	end

	local FINDS = { "a fish bone", "three hair ties", "the TV remote (Larry's now)", "a tooth. not yours.", "a crumpled receipt",
		"cat hair. so much cat hair.", "an old photo of Larry... from 1952?" }
	function G.search(player): boolean
		local P = G.players[player]
		if not P or not near(player, G.spot("Couch"), 12) then
			return false
		end
		local t = os.clock()
		if t - (P.lastSearch or -100) < 12 then
			G.notify(player, "You just searched the couch.", "Error")
			return false
		end
		P.lastSearch = t
		P.d.searches += 1
		if P.d.secrets.note and not P.d.secrets.key2 and P.d.searches >= 3 then
			giveSecret(player, "key2")
		else
			local cash = G.rand:NextInteger(1, 6)
			G.drop(cash, G.spot("Couch"), G.spot("Couch") + Vector3.new(-3, 3, 0))
			G.notify(player, ("You found %s and %s in the cushions."):format(Data.money(cash), FINDS[G.rand:NextInteger(1, #FINDS)]),
				"Meow")
		end
		return true
	end

	-- the basement
	local baseTryDoor = G.tryDoor
	G.tryDoor = function(player): boolean
		local P = G.players[player]
		if P and hasAllKeys(P) then
			if not P.d.secrets.basement then
				giveSecret(player, "basement")
				G.notify(player, "The key turns. The door creaks open. Cold air rises from below...", "Drone")
			end
			G.enterBasement(player)
			return true
		end
		return baseTryDoor(player)
	end
	function G.enterBasement(player)
		local base = G.world:FindFirstChild("Basement")
		local sp = base and base:FindFirstChild("BasementSpawn")
		local char = player.Character
		if sp and char then
			char:PivotTo(sp.CFrame + Vector3.new(0, 3, 0))
			G.tell(player, "basement", true)
		end
	end
	function G.leaveBasement(player): boolean
		local char = player.Character
		local hrp = G.hrpOf(player)
		if not char or not hrp or hrp.Position.Y > -50 then
			return false
		end
		char:PivotTo(CFrame.new(G.spot("Basement") + Vector3.new(-3, 3, 0)))
		G.tell(player, "basement", false)
		return true
	end
	function G.readLedger(player): boolean
		local P = G.players[player]
		local base = G.world:FindFirstChild("Basement")
		local ledger = base and base:FindFirstChild("Ledger")
		if not P or not ledger or not near(player, ledger.Position, 14) then
			return false
		end
		giveSecret(player, "ledger")
		G.tell(player, "note", Data.LEDGER)
		return true
	end
	function G.takeCollar(player): boolean
		local P = G.players[player]
		local base = G.world:FindFirstChild("Basement")
		local col = base and base:FindFirstChild("AncientCollar")
		if not P or not col or P.d.secrets.collar or not near(player, col.Position, 14) then
			return false
		end
		giveSecret(player, "collar")
		if player == G.owner then
			L.ancient = true
		end
		publishLevel()
		G.syncPlayer(player)
		G.notify(player, "You took the Ancient Collar. Larry is wearing it when you get upstairs. Bills x2. How did he...", "Drone")
		return true
	end

	-- for tests
	G.debug = function()
		return { gerald = gerald, kid = kid, vac = vac, ev = ev }
	end

	---------------------------------------------------------------- loops
	local acc = 0
	table.insert(G.onStep, function(t: number, dt: number)
		acc += dt
		if acc >= 1 / 30 then
			local step = acc
			acc = 0
			pickups()
			stepVac(step)
			stepMice(os.clock(), step)
			stepGerald(t)
		end
	end)
	table.insert(G.onSecond, function(_t: number, _dt: number)
		local t = os.clock()
		ensureVac()
		autoFeed()
		stepPlant()
		stepKid()
		chatter(t)
		-- event over?
		if ev and t > ev.ends + 2 then
			if ev.kind == "kid" or ev.kind == "package" then
				if workspace:GetAttribute("Doorbell") == ev.kind then
					setDoorbell("")
				end
			end
			if ev.kind ~= "mice" or next(G.mice) == nil then
				ev = nil
			end
		end
		if not ev and not gerald and not kid and G.owner and t >= nextEvent then
			nextEvent = t + G.rand:NextNumber(E.every[1], E.every[2])
			local options = { "mice", "mice", "gerald", "gerald", "kid", "kid", "package" }
			if G.night() then
				table.insert(options, "outage")
			end
			G.startEvent(options[G.rand:NextInteger(1, #options)])
		end
	end)
	table.insert(G.onInit, function()
		billFolder = Instance.new("Folder")
		billFolder.Name = "Bills"
		billFolder.Parent = workspace
		state = workspace:WaitForChild("LarryState")
		geraldState = Instance.new("Folder")
		geraldState.Name = "GeraldState"
		geraldState:SetAttribute("Active", false)
		geraldState.Parent = workspace
		workspace:SetAttribute("Doorbell", "")
		nextEvent = os.clock() + 50
		publishLevel()
	end)
	table.insert(G.onPlayerAdded, function(_player)
		publishLevel()
	end)
end
