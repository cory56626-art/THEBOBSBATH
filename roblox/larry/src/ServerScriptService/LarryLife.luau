-- LarryLife: Larry's life and times (server).
--   * The calendar: a day lasts 12 minutes (the day/night cycle), a month is 4 days, each month has a theme and a
--     bonus (Spooky Month, Holidays...). Larry has a birthday (March 2nd): cake, presents, double bills all day.
--   * Starving: at 0 hunger he starts to swell. Feed him in time, or he explodes (a cartoon pop of black fluff).
--     Then you can adopt him again (he walks out of the basement as a kitten... he always comes back), and an urn
--     goes on the memorial shelf.
--   * Carrying: take an item from the pantry to hold it; pour it in the bowl, feed it to Larry, put it in the pot.
--   * Quests: what to do next, with an arrow to where it happens. Rewards drop as bills.
--   * Auto-save: soon after anything important, and the player sees the save icon.
return function(G)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local CollectionService = game:GetService("CollectionService")
	local Lighting = game:GetService("Lighting")
	local HttpService = game:GetService("HttpService")
	local Data = require(ReplicatedStorage:WaitForChild("LarryData"))
	local L = G.L
	local CAL = Data.CALENDAR
	local state: Instance

	local function ownerData()
		local P = G.owner and G.players[G.owner]
		return P and P.d
	end
	local function near(player, pos: Vector3, range: number): boolean
		local hrp = G.hrpOf(player)
		return hrp ~= nil and (Vector3.new(hrp.Position.X, 0, hrp.Position.Z) - Vector3.new(pos.X, 0, pos.Z)).Magnitude <= range
	end

	---------------------------------------------------------------- the calendar
	function G.today(): number
		local d = ownerData()
		return if d then d.day else CAL.start
	end
	function G.month(): number
		local m = Data.dateOf(G.today())
		return m
	end
	function G.isBirthday(): boolean
		local m, day = Data.dateOf(G.today())
		return m == CAL.birthday.month and day == CAL.birthday.day
	end
	-- this month's (and the birthday's) bonuses
	G.monthBonus = function(kind: string): number
		local m = G.month()
		local b = 1
		if kind == "bills" then
			b = (if m == 1 then 1.25 else 1) * (if G.isBirthday() then 2 else 1)
		elseif kind == "pet" and m == 2 then
			b = 2
		elseif kind == "plant" and m == 3 then
			b = 2
		elseif kind == "happyDecay" and m == 5 then
			b = 0.6
		elseif kind == "zoomies" and m == 6 then
			b = 2
		elseif kind == "hunger" and m == 8 then
			b = 1.4
		elseif kind == "xp" and m == 9 then
			b = 1.5
		elseif kind == "dish" and m == 11 then
			b = 2
		end
		return b
	end

	local function publishDate()
		if not state then
			return
		end
		local d = ownerData()
		local day = G.today()
		local m, dom, year = Data.dateOf(day)
		state:SetAttribute("Day", day)
		state:SetAttribute("Month", m)
		state:SetAttribute("DayOfMonth", dom)
		state:SetAttribute("Year", year)
		state:SetAttribute("Birthday", G.isBirthday())
		state:SetAttribute("Age", if d then day - d.born else 0)
		state:SetAttribute("Birthdays", if d then d.birthdays else 0)
		state:SetAttribute("Urns", HttpService:JSONEncode(if d then d.urns else {}))
	end
	G.publishDate = publishDate

	-- presents (birthday, and every morning in December)
	local function spawnGift(at: Vector3)
		local box = Instance.new("Part")
		box.Name = "Gift"
		box.Size = Vector3.new(1.8, 1.6, 1.8)
		box.Color = ({ Color3.fromRGB(220, 60, 70), Color3.fromRGB(70, 120, 220), Color3.fromRGB(80, 190, 110),
			Color3.fromRGB(240, 190, 50) })[G.rand:NextInteger(1, 4)]
		box.Anchored = true
		box.CanCollide = false
		box.CFrame = CFrame.new(at.X, 0.8, at.Z) * CFrame.Angles(0, G.rand:NextNumber(0, 6), 0)
		local ribbon = Instance.new("Part")
		ribbon.Name = "Ribbon"
		ribbon.Size = Vector3.new(1.9, 1.7, 0.35)
		ribbon.Color = Color3.fromRGB(255, 255, 255)
		ribbon.Anchored = true
		ribbon.CanCollide = false
		ribbon.CanQuery = false
		ribbon.CFrame = box.CFrame
		ribbon.Parent = box
		CollectionService:AddTag(box, "Gift")
		box.Parent = workspace
		return box
	end
	function G.openGift(player, gift: Instance): boolean
		local P = G.players[player]
		if not P or typeof(gift) ~= "Instance" or not CollectionService:HasTag(gift, "Gift") or not gift:IsA("BasePart") then
			return false
		end
		if not near(player, gift.Position, 14) then
			return false
		end
		local at = gift.Position
		gift:Destroy()
		local roll = G.rand:NextInteger(1, 4)
		if roll <= 2 then
			G.drop(math.floor(40 * Data.levelMult(L.level or 1)), at, at + Vector3.new(0, 3, 0))
			G.notify(player, "🎁 Cash!", "Buy")
		elseif roll == 3 then
			P.d.inv.Salmon = (P.d.inv.Salmon or 0) + 1
			G.notify(player, "🎁 A Fresh Salmon! (it's in the pantry)", "Buy")
		else
			P.d.inv.Catnip = (P.d.inv.Catnip or 0) + 1
			G.notify(player, "🎁 Catnip! (it's in the pantry)", "Buy")
		end
		G.fx("gift", at)
		G.syncPlayer(player)
		return true
	end

	-- the birthday cake
	local cake: BasePart? = nil
	local function startBirthday()
		local d = ownerData()
		if not d or d.lastBirthday == d.day then
			return
		end
		d.lastBirthday = d.day
		workspace:SetAttribute("Party", true)
		if not cake then
			local c = Instance.new("Part")
			c.Name = "Cake"
			c.Shape = Enum.PartType.Cylinder
			c.Size = Vector3.new(1.6, 3, 3)
			c.Color = Color3.fromRGB(250, 220, 230)
			c.Anchored = true
			c.CanCollide = false
			c.CFrame = CFrame.new(G.spot("Rug") + Vector3.new(4, 0.8, -3)) * CFrame.Angles(0, 0, math.pi / 2)
			CollectionService:AddTag(c, "Cake")
			c.Parent = workspace
			cake = c
		end
		for k = 1, 3 do
			spawnGift(G.spot("Rug") + Vector3.new(-6 + k * 3, 0, 5))
		end
		G.fx("birthday", G.larryPos())
		for player in G.players do
			G.notify(player, ("🎂 IT'S LARRY'S BIRTHDAY! He's turning %d. Give him the cake! Bills are worth double all day."):format(
				d.birthdays + 1), "Level")
		end
		G.say("is it... my birthday?")
		publishDate()
	end
	function G.giveCake(player): boolean
		local d = ownerData()
		if not cake or not d or not near(player, cake.Position, 14) or L.dead then
			return false
		end
		cake:Destroy()
		cake = nil
		d.birthdays += 1
		L.hunger = 100
		L.happy = 100
		G.fx("cake", G.larryPos())
		G.say(("i'm %d! best. day. ever."):format(d.birthdays))
		local lp = G.larryPos()
		for _ = 1, 5 do
			G.drop(20 * Data.levelMult(L.level or 1), lp, lp + Vector3.new(0, 4, 0))
		end
		G.addXp(80)
		G.quest(player, "birthday", 1)
		G.publishStats()
		publishDate()
		return true
	end

	local function endBirthday()
		workspace:SetAttribute("Party", false)
		if cake then
			cake:Destroy()
			cake = nil
		end
	end

	-- a new day starts at 6 in the morning
	function G.newDay()
		local d = ownerData()
		if not d then
			return
		end
		local oldMonth = G.month()
		d.day += 1
		local m, dom = Data.dateOf(d.day)
		if m ~= oldMonth then
			local theme = Data.MONTHS[m]
			G.fx("newmonth", m)
			for player in G.players do
				G.notify(player, ("📅 %s %s: %s! %s"):format(theme.icon, CAL.months[m], theme.name, theme.desc), "Level")
			end
		else
			G.fx("newday", d.day)
		end
		if workspace:GetAttribute("Party") then
			endBirthday()
		end
		if G.isBirthday() then
			startBirthday()
		end
		if m == 12 then
			spawnGift(G.spot("Rug") + Vector3.new(G.rand:NextNumber(-6, 6), 0, G.rand:NextNumber(-4, 4)))
		end
		local _ = dom
		publishDate()
	end

	---------------------------------------------------------------- starving and exploding
	local starveEnd = 0
	local function setStarving(on: boolean)
		L.starving = on
		state:SetAttribute("StarveEnd", if on then workspace:GetServerTimeNow() + (starveEnd - os.clock()) else 0)
	end

	local function explode()
		local d = ownerData()
		local at = G.larryPos()
		L.dead = true
		L.starving = false
		L.creepy = false
		state:SetAttribute("StarveEnd", 0)
		state:SetAttribute("Dead", true)
		G.doAction("dead", 99999)
		L.dead = true
		G.fx("explode", at)
		if d then
			d.deaths += 1
			local lived = d.day - d.born
			table.insert(d.urns, { n = d.deaths, days = lived })
			while #d.urns > 8 do
				table.remove(d.urns, 1)
			end
			for player in G.players do
				G.tell(player, "dead", { n = d.deaths, days = lived, level = L.level })
			end
		end
		-- the fluff he leaves behind
		for _ = 1, 3 do
			G.spawnMess("Fluff", at + Vector3.new(G.rand:NextNumber(-3, 3), 0, G.rand:NextNumber(-3, 3)))
		end
		publishDate()
		if G.owner then
			G.requestSave(G.owner)
		end
	end
	G.explode = explode

	function G.adopt(player): boolean
		local d = ownerData()
		if not L.dead or not d or not G.players[player] then
			return false
		end
		L.dead = false
		L.starving = false
		L.level, L.xp = 1, 0
		L.hunger, L.happy, L.bowl = 80, 70, math.max(L.bowl, 30)
		L.creepy = false
		L.lowSince = nil
		d.born = d.day
		state:SetAttribute("Dead", false)
		-- he walks out of the basement door
		L.pos = G.spot("Basement") + Vector3.new(4, 0, 0)
		L.from, L.to = L.pos, L.pos
		L.moving = false
		G.doAction("sit", 3, -math.pi / 2)
		G.fx("adopt", L.pos)
		G.publishLevel()
		G.publishStats()
		publishDate()
		for p in G.players do
			G.notify(p, if d.deaths > 1 then "Larry is back. From the basement. Again. He always comes back..."
				else "A kitten walks out of the basement. It's... Larry? He always comes back.", "Drone")
		end
		G.say("hi. i'm larry. feed me.")
		G.requestSave(player)
		return true
	end

	local function stepStarving()
		if L.dead then
			return
		end
		if not L.starving and L.hunger <= 0 then
			starveEnd = os.clock() + Data.STARVE.seconds
			setStarving(true)
			G.choose()
			for player in G.players do
				G.notify(player, ("⚠️ LARRY IS STARVING! Feed him in %d seconds or he'll EXPLODE!"):format(Data.STARVE.seconds), "Drone")
			end
			G.say("i'm... so... hungry...")
		elseif L.starving and L.hunger > 2 then
			setStarving(false)
			G.say("phew. that was close.")
			G.choose()
		elseif L.starving and os.clock() >= starveEnd then
			explode()
		end
	end
	G.starveNow = function()
		starveEnd = os.clock() - 1
	end

	---------------------------------------------------------------- carrying things
	function G.take(player, name: string): boolean
		local P = G.players[player]
		if not P or type(name) ~= "string" or not Data.ITEMS[name] or (P.d.inv[name] or 0) <= 0 then
			return false
		end
		if not near(player, G.spot("PantryFront"), 14) then
			return false
		end
		P.holding = name
		player:SetAttribute("Holding", name)
		G.fx("take", G.spot("PantryFront"))
		G.quest(player, "take", 1)
		return true
	end
	function G.putBack(player): boolean
		local P = G.players[player]
		if not P or not P.holding then
			return false
		end
		P.holding = nil
		player:SetAttribute("Holding", "")
		return true
	end

	---------------------------------------------------------------- quests
	local function publishQuest(player)
		local P = G.players[player]
		if not P then
			return
		end
		local q = Data.QUESTS[P.d.quest]
		if q then
			player:SetAttribute("Quest", q.text)
			player:SetAttribute("QuestProg", math.min(P.d.qprog, q.goal))
			player:SetAttribute("QuestGoal", q.goal)
			player:SetAttribute("QuestTarget", q.target)
		else
			player:SetAttribute("Quest", "Keep Larry happy, hire helpers, max your upgrades... and find his secrets.")
			player:SetAttribute("QuestProg", 0)
			player:SetAttribute("QuestGoal", 0)
			player:SetAttribute("QuestTarget", "")
		end
	end
	G.publishQuest = publishQuest

	G.quest = function(player, id: string, n: number)
		local P = G.players[player]
		if not P then
			return
		end
		local q = Data.QUESTS[P.d.quest]
		if not q then
			return
		end
		-- "plantBought" counts toward the plant quest's first half; watering finishes it
		if q.id ~= id then
			return
		end
		P.d.qprog += n
		if P.d.qprog >= q.goal then
			P.d.quest += 1
			P.d.qprog = 0
			local hrp = G.hrpOf(player)
			local at = if hrp then Vector3.new(hrp.Position.X, 0, hrp.Position.Z) else G.larryPos()
			G.drop(q.reward, at + Vector3.new(2, 0, 0), at + Vector3.new(0, 5, 0))
			G.tell(player, "quest", q.text, q.reward)
			G.requestSave(player)
		end
		publishQuest(player)
	end

	-- quests that are about a state, not an action
	local function pollQuests()
		for player, P in G.players do
			local q = Data.QUESTS[P.d.quest]
			if q then
				if q.id == "level5" then
					local before = P.d.qprog
					P.d.qprog = math.min(L.level or 1, q.goal) - 1
					if (L.level or 1) >= 5 then
						G.quest(player, "level5", 1)
					elseif before ~= P.d.qprog then
						publishQuest(player)
					end
				elseif q.id == "keys" then
					local n = 0
					for _, k in Data.KEYS do
						if P.d.secrets[k] then
							n += 1
						end
					end
					if n ~= P.d.qprog then
						P.d.qprog = n - 1
						G.quest(player, "keys", 1)
					end
				elseif q.id == "note" and P.d.secrets.note then
					G.quest(player, "note", 1)
				elseif q.id == "basement" and P.d.secrets.basement then
					G.quest(player, "basement", 1)
				elseif q.id == "upgradeStaff" then
					for _, lvl in L.staff do
						if lvl >= 2 then
							G.quest(player, "upgradeStaff", 1)
							break
						end
					end
				elseif q.id == "hire" and next(L.staff) ~= nil then
					G.quest(player, "hire", 1)
				elseif q.id == "collar" and (L.tiers.Collar or 0) >= 1 then
					G.quest(player, "collar", 1)
				end
			end
		end
	end

	---------------------------------------------------------------- saving
	local saveAt: { [any]: number } = {}
	function G.requestSave(player)
		if not player then
			return
		end
		saveAt[player] = math.min(saveAt[player] or math.huge, os.clock() + 4)
	end
	local function stepSaves()
		local t = os.clock()
		for player, at in saveAt do
			if t >= at then
				saveAt[player] = nil
				if G.players[player] then
					task.spawn(G.saveProfile, player)
				end
			end
		end
	end

	---------------------------------------------------------------- loops
	local lastClock = Lighting.ClockTime
	table.insert(G.onSecond, function(_t: number, _dt: number)
		-- a new day at 6am
		local h = Lighting.ClockTime
		if lastClock < 6 and h >= 6 and h < 12 then
			G.newDay()
		end
		lastClock = h
		stepStarving()
		pollQuests()
		stepSaves()
		if G.isBirthday() and not workspace:GetAttribute("Party") then
			local d = ownerData()
			if d and d.lastBirthday ~= d.day then
				startBirthday()
			end
		end
	end)
	table.insert(G.onInit, function()
		state = workspace:WaitForChild("LarryState")
		state:SetAttribute("Dead", false)
		state:SetAttribute("StarveEnd", 0)
		workspace:SetAttribute("Party", false)
		workspace:SetAttribute("Pot", "")
		publishDate()
	end)
	table.insert(G.onPlayerAdded, function(player)
		player:SetAttribute("Holding", "")
		publishQuest(player)
		publishDate()
	end)
end
