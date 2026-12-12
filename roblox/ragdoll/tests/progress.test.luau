-- Progression: levels, shop, daily streak, playtime, quests.
local Progress = require("../src/ReplicatedStorage/Progress")
local Weapons = require("../src/ReplicatedStorage/Weapons")

local fails = 0
local function check(c: any, msg: string)
	if not c then
		fails += 1
		print("FAIL: " .. msg)
	end
end

local r = Progress.new()
check(r.owned.fists and r.owned.bat and r.owned.grabber, "starts with fists, bat and grabber")
check(not r.owned.pistol, "no pistol yet")

-- levels
local total = 0
for l = 1, 11 do total += Progress.need(l) end
print(("XP to level 2: %d, to level 12: %d"):format(Progress.need(1), total))
local ups = Progress.addXp(r, Progress.need(1))
check(r.level == 2 and #ups == 1 and r.xp == 0, "levels up exactly")
check(r.cash == Progress.levelBonus(2), "level-up pays")
ups = Progress.addXp(r, 100000)
check(#ups > 5 and r.level > 8, "many levels at once")

-- shop
r = Progress.new()
check(Progress.canBuy(r, "pistol") == "level", "pistol needs level 2")
Progress.addXp(r, Progress.need(1))
r.cash = 100
check(Progress.canBuy(r, "pistol") == "cash", "pistol needs cash")
r.cash = 1000
check(Progress.buy(r, "pistol") == "ok" and r.owned.pistol and r.cash == 1000 - Weapons.BY_ID.pistol.price, "buys")
check(Progress.buy(r, "pistol") == "owned", "can't buy twice")
check(Progress.canBuy(r, "nope") == "unknown", "unknown weapon")

-- daily streak
r = Progress.new()
local g = Progress.claimDaily(r, 100)
check(g and g.streak == 1, "day 1")
check(Progress.claimDaily(r, 100) == nil, "once a day")
for d = 101, 106 do Progress.claimDaily(r, d) end
check(r.daily.streak == 7, "a week in a row: day 7")
g = Progress.claimDaily(r, 107)
check(g and g.streak == 7 and g.cash == 1000, "day 7 repeats")
g = Progress.claimDaily(r, 110)
check(g and g.streak == 1, "missed days: starts again")

-- playtime
r = Progress.new()
local claimed = {}
check(Progress.claimPlaytime(r, claimed, 1, 4) == nil, "not before 5 minutes")
check(Progress.claimPlaytime(r, claimed, 1, 5) ~= nil, "at 5 minutes")
check(Progress.claimPlaytime(r, claimed, 1, 9) == nil, "only once")

-- quests
local q1 = Progress.questsFor(500, 12345)
local q2 = Progress.questsFor(500, 12345)
local q3 = Progress.questsFor(501, 12345)
check(#q1 == 3 and q1[1].id == q2[1].id and q1[3].id == q2[3].id, "same quests all day")
check(q1[1].id ~= q1[2].id and q1[2].id ~= q1[3].id, "three different quests")
local differs = q1[1].id ~= q3[1].id or q1[2].id ~= q3[2].id or q1[3].id ~= q3[3].id
check(differs, "new quests the next day")
local seen = {}
for d = 1, 60 do for _, q in Progress.questsFor(d, 777) do seen[q.id] = true end end
local n = 0
for _ in seen do n += 1 end
check(n >= 12, "the pool gets used: " .. n)

r = Progress.new()
r.quests = { day = 1, list = { { id = "skull3", progress = 0, claimed = false }, { id = "break20", progress = 0, claimed = false },
	{ id = "blast5", progress = 0, claimed = false } } }
Progress.questEvent(r, "break", { "Left Femur", "bat" })
check(r.quests.list[1].progress == 0 and r.quests.list[2].progress == 1, "femur counts for bones, not skulls")
Progress.questEvent(r, "break", { "Skull", "pistol" })
check(r.quests.list[1].progress == 1, "skull counts")
Progress.questEvent(r, "ko", { "bat", "blunt" })
check(r.quests.list[3].progress == 0, "a bat KO isn't explosive")
Progress.questEvent(r, "ko", { "grenade", "blast" })
check(r.quests.list[3].progress == 1, "a grenade KO is")
check(Progress.claimQuest(r, 1) == nil, "can't claim unfinished")
local done = Progress.questEvent(r, "break", { "Skull" }, 5)
check(#done == 1 and done[1].id == "skull3", "skull quest done: " .. #done)
local cash0 = r.cash
check(Progress.claimQuest(r, 1) ~= nil and r.cash > cash0, "claim pays")
check(Progress.claimQuest(r, 1) == nil, "claim once")
check(Progress.refreshQuests(r, 2, 1) and r.quests.list[1].progress == 0, "new day, new quests")

-- fix-up of an old or broken record
local fixed = Progress.fix({ level = 3, cash = 40, owned = { pistol = true } })
check(fixed.level == 3 and fixed.cash == 40 and fixed.owned.pistol and fixed.owned.fists and fixed.stats.kos == 0, "fix")
check(Progress.fix(nil).level == 1, "fix nil")

print(if fails == 0 then "ALL PASSED" else fails .. " FAILED")
