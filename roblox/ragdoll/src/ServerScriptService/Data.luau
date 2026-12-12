--!strict
-- Each player's record (level, XP, cash, weapons, daily streak, quests, stats): loaded when they join, saved every
-- minute, when they leave and at shutdown. The rules live in Progress; this module applies them, tells the client
-- what changed and hands out the weapons they own.
--   local data = Data.new(ctx)   ctx = { remotes = { State, Notify }, giveTools = function(player) }
--   data:event(player, "break", { "Left Femur", "bat", "blunt" })   -- XP, cash, quests
--   data:request(player, action, arg) -> result (the client's menus: buy, daily, playtime, quest)

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Progress = require(RS:WaitForChild("Progress"))
local Weapons = require(RS:WaitForChild("Weapons"))

local Data = {}
Data.__index = Data

local STORE = "BonebreakData_v1"
local SAVE_EVERY = 60

type Session = {
	rec: Progress.Record,
	loaded: boolean,
	dirty: boolean,
	savedAt: number,
	joinedAt: number,
	claimed: { [number]: boolean }, -- playtime rewards claimed this session
	pushAt: number,
	pending: { xp: number, cash: number },
	queued: boolean?,
}

function Data.new(ctx: any)
	local self = setmetatable({}, Data)
	self.ctx = ctx
	self.sessions = {} :: { [Player]: Session }
	local ok, store = pcall(function()
		return DataStoreService:GetDataStore(STORE)
	end)
	self.store = if ok then store else nil
	return self
end

function Data.today(self: any): number
	return Progress.day(os.time())
end

function Data.load(self: any, player: Player)
	local s: Session = {
		rec = Progress.new(),
		loaded = false,
		dirty = false,
		savedAt = os.clock(),
		joinedAt = os.clock(),
		claimed = {},
		pushAt = 0,
		pending = { xp = 0, cash = 0 },
	}
	self.sessions[player] = s
	if self.store then
		for attempt = 1, 3 do
			local ok, got = pcall(function()
				return self.store:GetAsync("u" .. player.UserId)
			end)
			if ok then
				s.rec = Progress.fix(got)
				s.loaded = true
				break
			end
			task.wait(attempt)
		end
	end
	if not player.Parent then
		return
	end
	Progress.refreshQuests(s.rec, self:today(), player.UserId)
	self:push(player, true)
	self.ctx.giveTools(player)
end

function Data.save(self: any, player: Player, final: boolean?)
	local s = self.sessions[player]
	if not s or not self.store then
		return
	end
	if not s.loaded and not s.dirty then
		return -- never overwrite a record we couldn't read with an empty one
	end
	s.rec.stats.minutes += math.floor((os.clock() - s.savedAt) / 60 + 0.5)
	s.savedAt = os.clock()
	local rec = s.rec
	local ok = pcall(function()
		self.store:UpdateAsync("u" .. player.UserId, function(old)
			if not s.loaded and old ~= nil then
				return nil -- a record exists that we never loaded: leave it alone
			end
			return rec
		end)
	end)
	if ok then
		s.dirty = false
	end
	if final then
		self.sessions[player] = nil
	end
end

function Data.rec(self: any, player: Player): Progress.Record?
	local s = self.sessions[player]
	return s and s.rec
end

function Data.owns(self: any, player: Player, id: string): boolean
	local s = self.sessions[player]
	return s ~= nil and s.rec.owned[id] == true
end

-- what the client's HUD and menus show
function Data.snapshot(self: any, player: Player): any
	local s = self.sessions[player]
	if not s then
		return nil
	end
	local r = s.rec
	local today = self:today()
	-- a sparse table of numbers doesn't survive a remote: send one boolean per playtime gift
	local claimed = table.create(#Progress.PLAYTIME, false)
	for i in Progress.PLAYTIME do
		claimed[i] = s.claimed[i] == true
	end
	local quests = {}
	for _, q in r.quests.list do
		table.insert(quests, { id = q.id, progress = q.progress, claimed = q.claimed })
	end
	return {
		level = r.level,
		xp = r.xp,
		need = Progress.need(r.level),
		cash = r.cash,
		owned = r.owned,
		dailyNext = Progress.dailyNext(r, today),
		streak = r.daily.streak,
		quests = quests,
		minutes = (os.clock() - s.joinedAt) / 60,
		claimed = claimed,
		stats = r.stats,
		resetIn = (today + 1) * 86400 - os.time(),
	}
end

function Data.push(self: any, player: Player, now: boolean?)
	local s = self.sessions[player]
	if not s then
		return
	end
	local function send()
		s.pushAt = os.clock() + 0.25
		if self.sessions[player] == s then
			self.ctx.remotes.State:FireClient(player, self:snapshot(player))
		end
	end
	if now then
		send()
		return
	end
	if s.queued then
		return
	end
	local wait = s.pushAt - os.clock()
	if wait <= 0 then
		send()
	else
		s.queued = true
		task.delay(wait, function()
			s.queued = false
			send()
		end)
	end
end

local function levelUps(self: any, player: Player, ups: { number })
	for _, l in ups do
		self.ctx.remotes.Notify:FireClient(player, "level", { level = l, cash = Progress.levelBonus(l) })
		-- new weapons you can now buy
		for _, w in Weapons.LIST do
			if w.level == l then
				self.ctx.remotes.Notify:FireClient(player, "unlock", { id = w.id, name = w.name, price = w.price })
			end
		end
	end
end

local function grant(self: any, player: Player, s: Session, xp: number, cash: number, why: string?)
	if xp <= 0 and cash <= 0 then
		return
	end
	s.rec.cash += cash
	local ups = Progress.addXp(s.rec, xp)
	s.dirty = true
	if why then
		self.ctx.remotes.Notify:FireClient(player, "gain", { xp = xp, cash = cash, why = why })
	end
	levelUps(self, player, ups)
	self:push(player)
end

-- something a player did to a dummy
function Data.event(self: any, player: Player, event: string, tags: { string }?, n: number?)
	local s = self.sessions[player]
	if not s then
		return
	end
	local rec = s.rec
	local R = Progress.REWARD
	local xp, cash, why = 0, 0, nil :: string?
	if event == "hit" then
		xp = R.hit.xp
		rec.stats.hits += 1
	elseif event == "break" then
		local bone = tags and tags[1] or "Bone"
		local skull = bone == "Skull"
		xp = if skull then R.skull.xp else R.breakBone.xp
		cash = if skull then R.skull.cash else R.breakBone.cash
		why = bone
		rec.stats.breaks += 1
	elseif event == "vital" then
		xp, cash, why = R.vital.xp, R.vital.cash, tags and tags[1] or "Vital hit"
	elseif event == "ko" then
		xp, cash, why = R.ko.xp, R.ko.cash, "KO"
		rec.stats.kos += 1
	elseif event == "heal" then
		xp, cash, why = R.heal.xp, R.heal.cash, "Patched up"
	elseif event == "cannon" or event == "wreck" or event == "launch" or event == "throw" then
		xp, cash = R.trap.xp, R.trap.cash
	end
	-- quests
	if Progress.refreshQuests(rec, self:today(), player.UserId) then
		self.ctx.remotes.Notify:FireClient(player, "quests", {})
	end
	local done = Progress.questEvent(rec, event, tags, n)
	for _, q in done do
		local def = Progress.QUEST_BY_ID[q.id]
		self.ctx.remotes.Notify:FireClient(player, "questDone", { text = def.text, cash = def.cash, xp = def.xp })
	end
	if xp > 0 or cash > 0 then
		grant(self, player, s, xp, cash, why)
	elseif #done > 0 then
		s.dirty = true
		self:push(player)
	end
end

-- the client's menus
function Data.request(self: any, player: Player, action: any, arg: any): any
	local s = self.sessions[player]
	if not s or type(action) ~= "string" then
		return { ok = false, why = "loading" }
	end
	local rec = s.rec
	local res: any = { ok = false }
	if action == "state" then
		return { ok = true, state = self:snapshot(player) }
	elseif action == "buy" and type(arg) == "string" then
		local why = Progress.buy(rec, arg)
		res = { ok = why == "ok", why = why }
		if why == "ok" then
			s.dirty = true
			self.ctx.giveTools(player)
		end
	elseif action == "daily" then
		local g = Progress.claimDaily(rec, self:today())
		if g then
			s.dirty = true
			res = { ok = true, cash = g.cash, xp = g.xp, streak = g.streak }
			levelUps(self, player, g.ups)
		end
	elseif action == "playtime" and type(arg) == "number" then
		local g = Progress.claimPlaytime(rec, s.claimed, math.floor(arg), (os.clock() - s.joinedAt) / 60)
		if g then
			s.dirty = true
			res = { ok = true, cash = g.cash, xp = g.xp }
			levelUps(self, player, g.ups)
		end
	elseif action == "quest" and type(arg) == "number" then
		Progress.refreshQuests(rec, self:today(), player.UserId)
		local g = Progress.claimQuest(rec, math.floor(arg))
		if g then
			s.dirty = true
			res = { ok = true, cash = g.cash, xp = g.xp }
			levelUps(self, player, g.ups)
		end
	end
	self:push(player, true)
	res.state = self:snapshot(player)
	return res
end

function Data.tick(self: any)
	local now = os.clock()
	for player, s in self.sessions do
		if s.dirty and now - s.savedAt > SAVE_EVERY then
			task.spawn(self.save, self, player)
		end
	end
	local _ = Players
end

return Data
