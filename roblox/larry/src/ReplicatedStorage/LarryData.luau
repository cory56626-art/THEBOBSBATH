-- LarryData: Raise a Larry settings shared by the server and the client.

local Data = {}

-- care: stats go 0..100
Data.CARE = {
	hungerDecay = 100 / 480, -- per second: a full Larry is starving in 8 minutes
	happyDecay = 100 / 720, -- 12 minutes
	yarnSlows = 0.7, -- owning the yarn ball: happiness drops 30% slower
	litterFill = 100 / 300, -- the litter box fills on its own in 5 minutes
	litterUse = 22, -- and more each time Larry uses it
	messPenalty = 18, -- each mess on the floor costs this much "clean"
	litterPenalty = 0.35,
	eatRate = 22, -- hunger per second while eating
	petHappy = 10,
	petCooldown = 6,
	cleanPay = 2, -- cleaning up a mess pays a little
	scoopPay = 3,
	creepyBelow = 22, -- mood below this for creepyAfter seconds -> something is wrong with Larry
	creepyAfter = 40,
	creepyUntil = 35,
}

-- clicking Larry: $1 (+ collars), combos pay bonuses
Data.CLICK = {
	base = 1,
	maxPerSecond = 15,
	comboGap = 1.1, -- seconds between clicks to keep a combo
	happy = 0.35, -- a little happiness per click...
	annoyedAt = 11, -- ...unless you click faster than this many times a second (he hisses)
	bonus = { [25] = 5, [50] = 12, [100] = 30, [200] = 75, [500] = 250, [1000] = 600 },
}

-- the shop ("Larry Mart")
Data.ITEMS = {
	Kibble = { kind = "food", name = "Kibble", price = 15, food = 30, icon = "🥣",
		desc = "Crunchy. Larry tolerates it." },
	Tuna = { kind = "food", name = "Tuna Can", price = 40, food = 55, happy = 8, icon = "🐟",
		desc = "Larry's favourite smell in the world." },
	Salmon = { kind = "food", name = "Fresh Salmon", price = 90, food = 85, happy = 15, icon = "🍣",
		desc = "Fancy dinner. Purring guaranteed." },
	Catnip = { kind = "treat", name = "Catnip", price = 60, happy = 40, zoomies = 12, icon = "🌿",
		desc = "ZOOMIES! Clicks pay double while he zooms." },
	RedCollar = { kind = "upgrade", name = "Red Collar", price = 150, click = 1, icon = "🔴",
		desc = "+$1 per click. Comes with a little bell." },
	Yarn = { kind = "decor", name = "Yarn Ball", price = 200, icon = "🧶",
		desc = "Larry plays when bored. Happiness drops slower." },
	Bed = { kind = "decor", name = "Cozy Bed", price = 350, icon = "🛏️",
		desc = "Naps in a real bed make Larry happy." },
	ScratchPost = { kind = "decor", name = "Scratching Post", price = 500, icon = "🪵",
		desc = "Saves your couch. No more fluff on the floor." },
	AutoLitter = { kind = "decor", name = "Auto Litter Box", price = 900, icon = "🚽",
		desc = "Cleans the litter box by itself." },
	GoldCollar = { kind = "upgrade", name = "Golden Collar", price = 1500, click = 3, needs = "RedCollar", icon = "🟡",
		desc = "+$3 more per click. Very shiny." },
	LarryCam = { kind = "decor", name = "Larry Cam", price = 2000, income = 3, icon = "🎥",
		desc = "Larry goes LIVE. Fans send $3 every 4s while he's happy." },
	CatTree = { kind = "decor", name = "Cat Tree", price = 3500, income = 2, icon = "🌳",
		desc = "Larry's throne. +$2 every 4s while he's happy." },
	GoldenBowl = { kind = "decor", name = "Golden Bowl", price = 5000, icon = "🏆",
		desc = "Every bit of food counts twice." },
}
Data.SHOP = {
	{ title = "FOOD & TREATS", items = { "Kibble", "Tuna", "Salmon", "Catnip" } },
	{ title = "FOR LARRY", items = { "RedCollar", "Yarn", "Bed", "ScratchPost", "AutoLitter", "GoldCollar", "LarryCam",
		"CatTree", "GoldenBowl" } },
}
Data.INCOME_EVERY = 4 -- seconds between passive payouts (Larry Cam, Cat Tree) while Larry is happy
Data.INCOME_MOOD = 60

-- the starting state of a new save
Data.START = { money = 0, hunger = 70, happy = 70, litter = 10, bowl = 40, inv = { Kibble = 3 } }

-- how Larry feels
function Data.mood(hunger: number, clean: number, happy: number): number
	return hunger * 0.38 + clean * 0.24 + happy * 0.38
end
function Data.moodName(m: number): (string, string)
	if m >= 85 then
		return "Ecstatic", "😻"
	elseif m >= 65 then
		return "Happy", "😺"
	elseif m >= 45 then
		return "Okay", "🐱"
	elseif m >= 25 then
		return "Grumpy", "😾"
	end
	return "Miserable", "🙀"
end

-- the open floor Larry can walk across in straight lines
Data.WALK = { minX = -25, maxX = 25, minZ = -19, maxZ = 19 }
Data.SPEED = { walk = 7, run = 13, zoom = 24 }

-- what's written on the note under the basement door
Data.NOTE = "To whoever lives here now:\n\nFeed him. Every day. Never let him get hungry.\n"
	.. "He was here before me, and he was here before the people before me.\n\n"
	.. "Whatever you do, don't open the basement.\n\n— the last owner"

function Data.money(n: number): string
	n = math.floor(n)
	local s = tostring(n)
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	if out:sub(1, 1) == "," then
		out = out:sub(2)
	end
	return "$" .. out
end

return Data
