--!strict
-- Progression rules (pure logic, tested by tests/progress.test.luau): levels and XP, cash, the shop's unlock rules,
-- the daily reward streak, playtime rewards and the three daily quests. The server's Data module stores a player's
-- record and calls these; the client uses the same tables to draw the menus.

local Weapons = require(script and script.Parent and script.Parent:FindFirstChild("Weapons") or "./Weapons")

local Progress = {}

export type Quest = { id: string, progress: number, claimed: boolean }
export type Record = {
	v: number,
	level: number,
	xp: number, -- toward the next level
	cash: number,
	owned: { [string]: boolean },
	daily: { last: number, streak: number },
	quests: { day: number, list: { Quest } },
	stats: { [string]: number },
}

Progress.MAX_LEVEL = 100

-- XP needed to go from `level` to the next
function Progress.need(level: number): number
	return math.floor(45 * level ^ 1.55 + 0.5)
end

-- what each thing you do is worth
Progress.REWARD = {
	hit = { xp = 1, cash = 0 },
	breakBone = { xp = 6, cash = 4 },
	skull = { xp = 10, cash = 8 },
	ko = { xp = 20, cash = 15 },
	vital = { xp = 8, cash = 5 }, -- a shot that found something that matters (heart, spine, artery...)
	trap = { xp = 3, cash = 1 },
	heal = { xp = 8, cash = 5 },
}

function Progress.new(): Record
	local owned = {}
	for _, w in Weapons.LIST do
		if w.price == 0 and w.level <= 1 then
			owned[w.id] = true
		end
	end
	return {
		v = 1,
		level = 1,
		xp = 0,
		cash = 0,
		owned = owned,
		daily = { last = -1, streak = 0 },
		quests = { day = -1, list = {} },
		stats = { hits = 0, breaks = 0, kos = 0, minutes = 0 },
	}
end

-- an older or partial record, made whole
function Progress.fix(r: any): Record
	local fresh = Progress.new()
	if type(r) ~= "table" then
		return fresh
	end
	for k, v in fresh :: any do
		if type(r[k]) ~= type(v) then
			r[k] = v
		end
	end
	for id in fresh.owned do
		r.owned[id] = true
	end
	for k, v in fresh.stats do
		if type(r.stats[k]) ~= "number" then
			r.stats[k] = v
		end
	end
	r.level = math.clamp(math.floor(r.level), 1, Progress.MAX_LEVEL)
	return r
end

-- Adds XP; returns the levels reached (each level-up also pays cash)
function Progress.addXp(r: Record, xp: number): { number }
	local ups = {}
	if r.level >= Progress.MAX_LEVEL then
		return ups
	end
	r.xp += xp
	while r.level < Progress.MAX_LEVEL and r.xp >= Progress.need(r.level) do
		r.xp -= Progress.need(r.level)
		r.level += 1
		r.cash += Progress.levelBonus(r.level)
		table.insert(ups, r.level)
	end
	if r.level >= Progress.MAX_LEVEL then
		r.xp = 0
	end
	return ups
end

function Progress.levelBonus(level: number): number
	return 50 + level * 25
end

-- ---------------------------------------------------------------------------------------------- shop
-- "ok", or why not: "owned", "level", "cash", "unknown"
function Progress.canBuy(r: Record, id: string): string
	local w = Weapons.BY_ID[id]
	if not w then
		return "unknown"
	elseif r.owned[id] then
		return "owned"
	elseif r.level < w.level then
		return "level"
	elseif r.cash < w.price then
		return "cash"
	end
	return "ok"
end

function Progress.buy(r: Record, id: string): string
	local why = Progress.canBuy(r, id)
	if why == "ok" then
		r.cash -= Weapons.BY_ID[id].price
		r.owned[id] = true
	end
	return why
end

-- ---------------------------------------------------------------------------------------------- daily reward
-- a 7-day streak; miss a day and it starts again. Day 7 repeats once you're there.
Progress.DAILY = {
	{ cash = 100, xp = 40 },
	{ cash = 150, xp = 60 },
	{ cash = 220, xp = 80 },
	{ cash = 300, xp = 100 },
	{ cash = 400, xp = 130 },
	{ cash = 550, xp = 170 },
	{ cash = 1000, xp = 300 },
}

function Progress.day(t: number): number
	return math.floor(t / 86400)
end

-- the streak day you'd get if you claimed today, or nil if today's is already claimed
function Progress.dailyNext(r: Record, today: number): number?
	if r.daily.last == today then
		return nil
	end
	if r.daily.last == today - 1 then
		return math.min(r.daily.streak + 1, #Progress.DAILY)
	end
	return 1
end

function Progress.claimDaily(r: Record, today: number): { cash: number, xp: number, streak: number, ups: { number } }?
	local s = Progress.dailyNext(r, today)
	if not s then
		return nil
	end
	r.daily.last = today
	r.daily.streak = s
	local g = Progress.DAILY[s]
	r.cash += g.cash
	local ups = Progress.addXp(r, g.xp)
	return { cash = g.cash, xp = g.xp, streak = s, ups = ups }
end

-- ---------------------------------------------------------------------------------------------- playtime
-- claimable once each, in one session, after this many minutes in the game
Progress.PLAYTIME = {
	{ minutes = 5, cash = 50, xp = 25 },
	{ minutes = 10, cash = 80, xp = 40 },
	{ minutes = 20, cash = 130, xp = 60 },
	{ minutes = 30, cash = 180, xp = 80 },
	{ minutes = 45, cash = 250, xp = 110 },
	{ minutes = 60, cash = 400, xp = 160 },
}

function Progress.claimPlaytime(r: Record, claimed: { [number]: boolean }, i: number, minutesIn: number)
	local p = Progress.PLAYTIME[i]
	if not p or claimed[i] or minutesIn < p.minutes then
		return nil
	end
	claimed[i] = true
	r.cash += p.cash
	return { cash = p.cash, xp = p.xp, ups = Progress.addXp(r, p.xp) }
end

-- ---------------------------------------------------------------------------------------------- quests
-- event: what counts. A quest's `need` is how many. `match` narrows it by the event's info.
Progress.QUESTS = {
	{ id = "break20", text = "Break 20 bones", event = "break", need = 20, cash = 180, xp = 120 },
	{ id = "break50", text = "Break 50 bones", event = "break", need = 50, cash = 350, xp = 220 },
	{ id = "ko8", text = "Knock out 8 dummies", event = "ko", need = 8, cash = 200, xp = 140 },
	{ id = "ko20", text = "Knock out 20 dummies", event = "ko", need = 20, cash = 400, xp = 260 },
	{ id = "skull3", text = "Crack 3 skulls", event = "break", need = 3, match = "Skull", cash = 220, xp = 150 },
	{ id = "femur5", text = "Break 5 femurs", event = "break", match = "Femur", need = 5, cash = 220, xp = 150 },
	{ id = "cannon3", text = "Fire a dummy from the cannon 3 times", event = "cannon", need = 3, cash = 200, xp = 130 },
	{ id = "throw10", text = "Throw 10 dummies with the Grabber", event = "throw", need = 10, cash = 200, xp = 130 },
	{ id = "fall50", text = "Make a dummy fall 50+ studs", event = "fall", need = 1, cash = 250, xp = 160 },
	{ id = "crawl3", text = "Leave 3 dummies crawling", event = "crawl", need = 3, cash = 250, xp = 170 },
	{ id = "head10", text = "Land 10 headshots", event = "headshot", need = 10, cash = 240, xp = 160 },
	{ id = "blast5", text = "Knock out 5 dummies with explosives", event = "ko", match = "blast", need = 5, cash = 300, xp = 200 },
	{ id = "wreck3", text = "Hit 3 dummies with the wrecking ball", event = "wreck", need = 3, cash = 220, xp = 140 },
	{ id = "heal5", text = "Patch up 5 dummies with the Medkit", event = "heal", need = 5, cash = 200, xp = 140 },
	{ id = "bat15", text = "Break 15 bones with the Bat", event = "break", match = "bat", need = 15, cash = 220, xp = 150 },
	{ id = "launch5", text = "Launch 5 dummies: trampoline, pad or crash sled", event = "launch", need = 5, cash = 180, xp = 120 },
}
Progress.QUEST_BY_ID = {}
for _, q in Progress.QUESTS do
	Progress.QUEST_BY_ID[q.id] = q
end

-- three different quests for this player today (the same all day)
function Progress.questsFor(today: number, userId: number): { Quest }
	local seed = (today * 7919 + (userId % 1000003) * 104729) % 2147483647
	local function rnd(): number
		seed = (seed * 48271) % 2147483647
		return seed
	end
	for _ = 1, 3 do
		rnd()
	end
	local picked, out = {}, {}
	while #out < 3 do
		local q = Progress.QUESTS[rnd() % #Progress.QUESTS + 1]
		-- not two of the same kind of thing
		local key = q.event .. (q.match or "")
		if not picked[key] then
			picked[key] = true
			table.insert(out, { id = q.id, progress = 0, claimed = false })
		end
	end
	return out
end

-- make sure the record holds today's quests
function Progress.refreshQuests(r: Record, today: number, userId: number): boolean
	if r.quests.day ~= today then
		r.quests.day = today
		r.quests.list = Progress.questsFor(today, userId)
		return true
	end
	return false
end

-- Counts an event toward the quests. `tags` are the things it can match (a bone name, a weapon id, a kind).
-- Returns the quests that just got done.
function Progress.questEvent(r: Record, event: string, tags: { string }?, amount: number?): { Quest }
	local done = {}
	for _, q in r.quests.list do
		local def = Progress.QUEST_BY_ID[q.id]
		if def and def.event == event and q.progress < def.need then
			local ok = def.match == nil
			if not ok and tags then
				for _, tag in tags do
					if string.find(tag, def.match :: string, 1, true) then
						ok = true
						break
					end
				end
			end
			if ok then
				q.progress = math.min(def.need, q.progress + (amount or 1))
				if q.progress >= def.need then
					table.insert(done, q)
				end
			end
		end
	end
	return done
end

function Progress.claimQuest(r: Record, i: number)
	local q = r.quests.list[i]
	local def = q and Progress.QUEST_BY_ID[q.id]
	if not q or not def or q.claimed or q.progress < def.need then
		return nil
	end
	q.claimed = true
	r.cash += def.cash
	return { cash = def.cash, xp = def.xp, ups = Progress.addXp(r, def.xp) }
end

return Progress
