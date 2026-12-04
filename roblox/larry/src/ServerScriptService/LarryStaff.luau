-- LarryStaff: the helpers who walk around the apartment and do the chores (server).
--   Grandma Ruth  1 fills the bowl from the pantry  2 pets Larry when he's sad  3 cleans messes
--                 4 buys Kibble when the pantry runs out  5 gives Larry treats
--   Mop-Bot 3000  1 cleans messes  2 scoops the litter box  3 waters the Money Plant  4 twice as fast  5 picks up bills
--   Sir Barnaby   1 picks up bills and hands them to you  2 faster  3 chases Gerald out  4 answers the door  5 +25% bills
-- Each helper is published as a folder of attributes in workspace.Staff (the client draws and animates them).
return function(G)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local Data = require(ReplicatedStorage:WaitForChild("LarryData"))
	local L = G.L

	local folder: Folder
	local staff: { [string]: any } = {}

	local function flat(v: Vector3): Vector3
		return Vector3.new(v.X, 0, v.Z)
	end
	local function inRoom(v: Vector3): Vector3
		return Vector3.new(math.clamp(v.X, -29, 29), 0, math.clamp(v.Z, -23, 23))
	end

	local function home(name: string): Vector3
		return G.spot(if name == "Grandma" then "GrandmaHome" elseif name == "MopBot" then "VacDock" else "ButlerHome")
	end

	local function posOf(st, t: number): Vector3
		if not st.moving then
			return st.pos
		end
		local dist = (st.to - st.from).Magnitude
		local f = if dist < 0.01 then 1 else math.clamp((t - st.moveStart) * st.speed / dist, 0, 1)
		return st.from:Lerp(st.to, f)
	end

	local function publish(st)
		local f = st.folder
		f:SetAttribute("Tier", L.staff[st.name] or 0)
		f:SetAttribute("Action", st.action)
		f:SetAttribute("From", st.from)
		f:SetAttribute("To", st.to)
		f:SetAttribute("Pos", st.pos)
		f:SetAttribute("Moving", st.moving)
		f:SetAttribute("MoveStart", st.moveStart)
		f:SetAttribute("Speed", st.speed)
		f:SetAttribute("Yaw", st.yaw)
		f:SetAttribute("Carry", st.carryText or "")
	end

	local function ensure(name: string)
		if staff[name] or (L.staff[name] or 0) <= 0 or not folder then
			return
		end
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = folder
		local p = home(name)
		local st = { name = name, folder = f, pos = p, from = p, to = p, moving = false, moveStart = 0, speed = 6, yaw = 0,
			action = "idle", holdUntil = 0, cb = nil, busy = false, carry = 0, carryText = "", cd = {} }
		staff[name] = st
		publish(st)
	end

	local function speedOf(name: string): number
		local lvl = L.staff[name] or 1
		return Data.STAFF[name].speed[math.clamp(lvl, 1, 5)]
	end

	-- walk to a point, then do `action` for `hold` seconds, then call `cb`
	local function go(st, target: Vector3, action: string, hold: number, cb: (() -> ())?)
		local t = G.now()
		st.pos = posOf(st, t)
		st.from = st.pos
		st.to = inRoom(target)
		st.moving = (st.to - st.from).Magnitude > 0.3
		st.moveStart = t
		st.speed = speedOf(st.name)
		if st.moving then
			local d = st.to - st.from
			st.yaw = math.atan2(-d.X, -d.Z)
		end
		st.action = if st.moving then "walk" else action
		st.arrive = t + (st.to - st.from).Magnitude / st.speed
		st.next = { action = action, hold = hold, cb = cb }
		st.busy = true
		publish(st)
	end

	local function standNear(target: Vector3, from: Vector3, gap: number): Vector3
		local d = flat(from - target)
		d = if d.Magnitude > 0.1 then d.Unit else Vector3.xAxis
		return target + d * gap
	end

	local function nearestMess(from: Vector3): BasePart?
		local best, bestD = nil, math.huge
		for m in G.messes do
			local d = (flat(m.Position) - from).Magnitude
			if d < bestD then
				best, bestD = m, d
			end
		end
		return best
	end
	local function nearestBill(from: Vector3): BasePart?
		local best, bestD = nil, math.huge
		for part in G.bills do
			local d = (flat(part.Position) - from).Magnitude
			if d < bestD then
				best, bestD = part, d
			end
		end
		return best
	end
	local function ownerData()
		local P = G.owner and G.players[G.owner]
		return P and P.d
	end
	local function cleanUp(m: BasePart)
		if G.messes[m] then
			G.messes[m] = nil
			G.fx("clean", m.Position)
			m:Destroy()
			G.publishStats()
		end
	end
	-- pick a bill up (it's carried, not paid yet)
	local function grabBill(st, part: BasePart)
		local b = G.bills[part]
		if b then
			st.carry += b.value
			st.carryText = Data.money(st.carry)
			G.bills[part] = nil
			G.fx("grab", part.Position)
			part:Destroy()
		end
	end
	local function deliver(st)
		local hrp = G.owner and G.hrpOf(G.owner)
		if st.carry <= 0 or not hrp then
			return false
		end
		go(st, standNear(flat(hrp.Position), st.pos, 3.5), "hand", 1.0, function()
			if G.owner and G.players[G.owner] then
				local bonus = if st.name == "Butler" and (L.staff.Butler or 0) >= 5 then 1.25 else 1
				local amount = math.floor(st.carry * bonus + 0.5)
				G.give(G.owner, amount)
				G.fx("handover", posOf(st, G.now()), amount, G.owner.UserId)
			end
			st.carry = 0
			st.carryText = ""
		end)
		return true
	end

	---------------------------------------------------------------- what each helper does next
	local function grandma(st, lvl: number, t: number)
		local d = ownerData()
		if not L.dead and L.bowl < 35 and d then
			for _, food in { "Kibble", "Tuna", "Salmon" } do
				if (d.inv[food] or 0) > 0 then
					go(st, G.spot("PantryFront"), "grab", 0.8, function()
						local dd = ownerData()
						if not dd or (dd.inv[food] or 0) <= 0 then
							return
						end
						dd.inv[food] -= 1
						if dd.inv[food] <= 0 then
							dd.inv[food] = nil
						end
						G.syncPlayer(G.owner)
						st.carryText = Data.ITEMS[food].name
						go(st, G.spot("Bowl") + Vector3.new(-2.5, 0, 0), "pour", 1.2, function()
							local _, bowl = G.tier("Bowl")
							L.bowl = math.min(100, L.bowl + Data.ITEMS[food].food * (if bowl then bowl.mult else 1))
							G.fx("pour", G.spot("Bowl"))
							st.carryText = ""
							G.publishStats()
						end)
					end)
					return
				end
			end
			-- level 4: she goes shopping herself
			if lvl >= 4 and t >= (st.cd.shop or 0) and d.money >= Data.ITEMS.Kibble.price then
				st.cd.shop = t + 25
				go(st, G.spot("Computer"), "type", 1.5, function()
					local dd = ownerData()
					if dd and dd.money >= Data.ITEMS.Kibble.price then
						G.give(G.owner, -Data.ITEMS.Kibble.price)
						dd.inv.Kibble = (dd.inv.Kibble or 0) + 1
						G.syncPlayer(G.owner)
						G.notify(G.owner, "Grandma Ruth bought Kibble with your money. She says you're welcome.", "Buy")
					end
				end)
				return
			end
		end
		local lp = G.larryPos()
		if lvl >= 2 and not L.dead and L.happy < 55 and t >= (st.cd.pet or 0) then
			st.cd.pet = t + 20
			go(st, standNear(lp, st.pos, 3), "pet", 2.5, function()
				G.addHappy(12)
				G.react("purr", 3, G.yawToward(G.larryPos(), posOf(st, G.now())))
				G.fx("pet", G.larryPos())
				G.publishStats()
			end)
			return
		end
		if lvl >= 3 then
			local m = nearestMess(st.pos)
			if m then
				go(st, flat(m.Position), "clean", 1.0, function()
					cleanUp(m)
				end)
				return
			end
		end
		if lvl >= 5 and not L.dead and t >= (st.cd.treat or 0) then
			st.cd.treat = t + 90
			go(st, standNear(lp, st.pos, 3), "pet", 1.5, function()
				G.addHappy(15)
				G.fx("eat", G.larryPos())
				G.say("grandma's treats are the best")
			end)
			return
		end
		go(st, home(st.name), "knit", 4, nil)
	end

	local function mopbot(st, lvl: number, t: number)
		local m = nearestMess(st.pos)
		if m then
			go(st, flat(m.Position), "clean", 0.8, function()
				cleanUp(m)
			end)
			return
		end
		if lvl >= 2 and L.litter >= 40 then
			go(st, G.spot("Litter"), "clean", 1.5, function()
				L.litter = 0
				G.fx("scoop", G.spot("Litter"))
				local d = ownerData()
				if d and L.owned.MoneyPlant then
					d.inv.Fertilizer = (d.inv.Fertilizer or 0) + 1
					G.syncPlayer(G.owner)
				end
				G.publishStats()
			end)
			return
		end
		if lvl >= 3 and L.owned.MoneyPlant and G.plant and os.clock() >= G.plant.waterUntil and G.plantPos then
			go(st, flat(G.plantPos()) + Vector3.new(3, 0, 0), "water", 1.2, function()
				G.water(nil)
			end)
			return
		end
		if lvl >= 5 then
			local b = nearestBill(st.pos)
			if b then
				go(st, flat(b.Position), "grab", 0.2, function()
					grabBill(st, b)
				end)
				return
			end
			if deliver(st) then
				return
			end
		end
		local _ = t
		go(st, home(st.name), "charge", 3, nil)
	end

	local function butler(st, lvl: number, t: number)
		local gp = G.geraldPos and G.geraldPos()
		if lvl >= 3 and gp then
			go(st, standNear(gp, st.pos, 2.5), "shoo", 0.8, function()
				for _ = 1, 3 do
					if G.owner and G.players[G.owner] then
						G.players[G.owner].lastShoo = 0
						G.shoo(G.owner)
					end
				end
				G.say("thank you, barnaby")
			end)
			return
		end
		local bell = workspace:GetAttribute("Doorbell")
		if lvl >= 4 and (bell == "kid" or bell == "package") and G.owner then
			go(st, G.spot("DoorInside"), "hand", 1.0, function()
				if bell == "kid" then
					G.letIn(G.owner, true)
				else
					G.openPackage(G.owner, true)
				end
			end)
			return
		end
		local b = nearestBill(st.pos)
		if b and st.carry < 60 then
			go(st, flat(b.Position), "grab", 0.25, function()
				grabBill(st, b)
			end)
			return
		end
		if deliver(st) then
			return
		end
		local _ = t
		go(st, home(st.name), "idle", 3, nil)
	end

	local BRAINS = { Grandma = grandma, MopBot = mopbot, Butler = butler }

	local function step()
		local t = G.now()
		for name, st in staff do
			if st.busy then
				if st.moving and t >= st.arrive then
					st.pos = st.to
					st.from = st.to
					st.moving = false
					st.action = st.next and st.next.action or "idle"
					st.holdUntil = t + (st.next and st.next.hold or 0.5)
					publish(st)
				elseif not st.moving and t >= st.holdUntil then
					local cb = st.next and st.next.cb
					st.next = nil
					st.busy = false
					if cb then
						cb()
					end
				end
			end
			if not st.busy then
				BRAINS[name](st, L.staff[name] or 1, os.clock())
			end
		end
	end

	---------------------------------------------------------------- for other modules
	function G.staffPos(name: string): Vector3?
		local st = staff[name]
		return st and posOf(st, G.now())
	end
	function G.staffYaw(name: string): number?
		local st = staff[name]
		return st and st.yaw
	end
	function G.staffMoving(name: string): boolean
		local st = staff[name]
		return st ~= nil and st.moving
	end
	G.onStaffChanged = function(name: string)
		ensure(name)
		local st = staff[name]
		if st then
			publish(st)
		end
	end
	G.staffDebug = function()
		return staff
	end

	local acc = 0
	table.insert(G.onStep, function(_t: number, dt: number)
		acc += dt
		if acc >= 0.1 then
			acc = 0
			step()
		end
	end)
	table.insert(G.onInit, function()
		folder = Instance.new("Folder")
		folder.Name = "Staff"
		folder.Parent = workspace
	end)
	table.insert(G.onPlayerAdded, function(_player)
		for name in Data.STAFF do
			ensure(name)
		end
	end)
end
