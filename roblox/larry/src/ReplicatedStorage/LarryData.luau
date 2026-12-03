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
	cleanPay = 2, -- cleaning up a mess drops a little cash
	scoopPay = 3,
	creepyBelow = 22, -- mood below this for creepyAfter seconds -> something is wrong with Larry
	creepyAfter = 40,
	creepyUntil = 35,
}

-- clicking Larry drops a dollar bill (more with collars and levels; double during zoomies). Combos drop stacks.
Data.CLICK = {
	base = 1,
	maxPerSecond = 15,
	comboGap = 1.1,
	happy = 0.35,
	annoyedAt = 11,
	bonus = { [25] = 5, [50] = 12, [100] = 30, [200] = 75, [500] = 250, [1000] = 600 },
}

-- money on the floor
Data.BILLS = {
	max = 90, -- bills on the floor at once (older ones merge into new drops)
	pickup = 5, -- walk this close to pick a bill up
	magnet = 20, -- ...with the Money Magnet
	tapRange = 40, -- or tap a bill this close
	life = 300, -- seconds before a bill blows away
}

-- Larry levels up from care and attention: each level pays 15% more per click and he grows a little
Data.LEVEL = {
	xp = { click = 1, feed = 8, pet = 6, clean = 4, cook = 15, event = 20, scoop = 4 },
	max = 30,
}
function Data.xpFor(level: number): number
	return math.floor(40 * level ^ 1.5)
end
function Data.levelMult(level: number): number
	return 1 + 0.15 * (level - 1)
end
function Data.levelScale(level: number): number
	return math.min(1.5, 1 + 0.035 * (level - 1))
end

-- the computer: LarryMart.exe
Data.ITEMS = {
	-- food and treats (go in your inventory: tap them to feed Larry)
	Kibble = { kind = "food", name = "Kibble", price = 15, food = 30, icon = "🥣", desc = "Crunchy. Larry tolerates it." },
	Tuna = { kind = "food", name = "Tuna Can", price = 40, food = 55, happy = 8, icon = "🐟",
		desc = "Larry's favourite smell in the world." },
	Salmon = { kind = "food", name = "Fresh Salmon", price = 90, food = 85, happy = 15, icon = "🍣",
		desc = "Fancy dinner. Purring guaranteed." },
	Catnip = { kind = "treat", name = "Catnip", price = 60, happy = 40, zoomies = 12, icon = "🌿",
		desc = "ZOOMIES! Bills are worth double while he zooms." },
	-- ingredients (cook them on the stove)
	Fish = { kind = "ingredient", name = "Raw Fish", price = 12, icon = "🐠", desc = "For cooking. Do not let Larry see it." },
	Milk = { kind = "ingredient", name = "Milk", price = 8, icon = "🥛", desc = "For cooking." },
	Egg = { kind = "ingredient", name = "Egg", price = 8, icon = "🥚", desc = "For cooking." },
	Flour = { kind = "ingredient", name = "Flour", price = 6, icon = "🌾", desc = "For cooking." },
	Cheese = { kind = "ingredient", name = "Cheese", price = 10, icon = "🧀", desc = "For cooking." },
	MysteryMeat = { kind = "ingredient", name = "Mystery Meat", price = 25, icon = "🍖",
		desc = "The label just says 'meat?'. For cooking, probably." },
	-- stuff for Larry and the apartment
	RedCollar = { kind = "upgrade", name = "Red Collar", price = 150, click = 1, icon = "🔴", desc = "+$1 per bill. Comes with a bell." },
	Yarn = { kind = "decor", name = "Yarn Ball", price = 200, icon = "🧶", desc = "Larry plays when bored. Happiness drops slower." },
	Bed = { kind = "decor", name = "Cozy Bed", price = 350, icon = "🛏️", desc = "Naps in a real bed make Larry happy." },
	ScratchPost = { kind = "decor", name = "Scratching Post", price = 500, icon = "🪵", desc = "Saves your couch. No more fluff." },
	MoneyPlant = { kind = "decor", name = "Money Plant", price = 750, icon = "🪴",
		desc = "Water it and it grows cash. Litter fertilizer makes it grow 3x faster. Yes, that litter." },
	GoldCollar = { kind = "upgrade", name = "Golden Collar", price = 1500, click = 3, needs = "RedCollar", icon = "🟡",
		desc = "+$3 more per bill. Very shiny." },
	LarryCam = { kind = "decor", name = "Larry Cam", price = 2000, income = 4, icon = "🎥",
		desc = "Larry goes LIVE. Fans throw $4 bills every 4s while he's happy." },
	MoneyMagnet = { kind = "upgrade", name = "Money Magnet", price = 2500, icon = "🧲",
		desc = "Bills fly to you from across the room." },
	CatTree = { kind = "decor", name = "Cat Tree", price = 3500, income = 3, icon = "🌳", desc = "Larry's throne. +$3 bills every 4s." },
	GoldenBowl = { kind = "decor", name = "Golden Bowl", price = 5000, icon = "🏆", desc = "Every bit of food counts twice." },
	LarryStatue = { kind = "decor", name = "Larry Statue", price = 25000, income = 15, icon = "🗿",
		desc = "A golden statue of Larry. He stares at it for hours. +$15 every 4s." },
	-- helpers: they do the chores
	AutoFeeder = { kind = "decor", name = "Auto Feeder", price = 800, icon = "🤖",
		desc = "Pours food from your inventory into the bowl when it runs low." },
	AutoLitter = { kind = "decor", name = "Auto Litter Box", price = 900, icon = "🚽", desc = "Cleans the litter box by itself." },
	RoboVac = { kind = "decor", name = "Robo Vac", price = 1200, icon = "🧹",
		desc = "Cleans up messes on its own. Larry WILL ride it." },
	-- cooked dishes (made on the stove, not sold)
	Milkshake = { kind = "dish", name = "Fish Milkshake", food = 60, happy = 15, icon = "🥤" },
	Pancakes = { kind = "dish", name = "Larry Pancakes", food = 50, happy = 35, buff = 90, icon = "🥞",
		desc = "Bills are worth double for 90 seconds." },
	Omelette = { kind = "dish", name = "Fish Omelette", food = 75, happy = 10, icon = "🍳" },
	FishPizza = { kind = "dish", name = "Fish Pizza", food = 90, happy = 30, icon = "🍕" },
	NipLatte = { kind = "dish", name = "Nip Latte", happy = 40, zoomies = 20, icon = "☕" },
	CheesyMilk = { kind = "dish", name = "Cheesy Milk", food = 40, happy = 20, icon = "🥛" },
	MysteryPie = { kind = "dish", name = "Mystery Pie", food = 70, happy = -10, icon = "🥧" },
	MidnightStew = { kind = "dish", name = "Midnight Stew", food = 40, happy = 10, secret = "key3", icon = "🍲" },
	WeirdSoup = { kind = "dish", name = "Weird Soup", food = 30, happy = 0, icon = "🥣" },
	BurntMush = { kind = "dish", name = "Burnt Mush", food = 0, happy = -15, icon = "💩", refuse = true },
	Fertilizer = { kind = "special", name = "Litter Fertilizer", icon = "💩", desc = "From the litter box. For the Money Plant." },
}
Data.SHOP = {
	{ title = "FOOD & TREATS", items = { "Kibble", "Tuna", "Salmon", "Catnip" } },
	{ title = "INGREDIENTS (cook on the stove)", items = { "Fish", "Milk", "Egg", "Flour", "Cheese", "MysteryMeat" } },
	{ title = "HELPERS", items = { "AutoFeeder", "AutoLitter", "RoboVac" } },
	{ title = "FOR LARRY", items = { "RedCollar", "Yarn", "Bed", "ScratchPost", "MoneyPlant", "GoldCollar", "LarryCam",
		"MoneyMagnet", "CatTree", "GoldenBowl", "LarryStatue" } },
}
-- things you can feed from the inventory bar (in this order)
Data.FEEDABLE = { "Kibble", "Tuna", "Salmon", "Catnip", "Milkshake", "Pancakes", "Omelette", "FishPizza", "NipLatte", "CheesyMilk",
	"MysteryPie", "MidnightStew", "WeirdSoup", "BurntMush" }
Data.INGREDIENTS = { "Fish", "Milk", "Egg", "Flour", "Cheese", "MysteryMeat", "Catnip" }

-- the stove: up to 3 ingredients; the combination decides the dish
Data.RECIPES = {
	["Fish+Milk"] = "Milkshake",
	["Egg+Flour+Milk"] = "Pancakes",
	["Egg+Fish"] = "Omelette",
	["Cheese+Fish+Flour"] = "FishPizza",
	["Catnip+Milk"] = "NipLatte",
	["Cheese+Milk"] = "CheesyMilk",
	["Flour+MysteryMeat"] = "MysteryPie",
	["Catnip+Egg+MysteryMeat"] = "MidnightStew", -- ...but only at night. In daylight it's just weird.
}
function Data.recipeKey(list: { string }): string
	local l = table.clone(list)
	table.sort(l)
	return table.concat(l, "+")
end

Data.INCOME_EVERY = 4
Data.INCOME_MOOD = 60
Data.PLANT = { every = 40, fertilized = 3, waterFor = 240, fertFor = 180, value = 12 }

-- the starting state of a new save
Data.START = { money = 0, hunger = 70, happy = 70, litter = 10, bowl = 40, inv = { Kibble = 3, Fish = 1, Milk = 1 } }

-- events: something happens every couple of minutes
Data.EVENTS = { every = { 90, 170 }, mice = 5, mouseValue = 12, visitorPay = 30, geraldTaps = 6, geraldStay = 35 }

-- things Larry says (speech bubbles)
Data.LINES = {
	happy = { "i love you. i love money more.", "purr.exe", "this is the life", "you may continue clicking", "meow (affectionate)",
		"rate this apartment: 10/10 would loaf", "😌", "i am the main character" },
	hungry = { "FOOD. NOW.", "i haven't eaten in 4 minutes", "the bowl. look at the bowl.", "i can see my ribs (i can't)",
		"feed me or face consequences", "meow (threatening)" },
	dirty = { "this place is a dump", "who did this (it was me)", "clean. it. up.", "i refuse to live like this" },
	sad = { "...", "nobody loves larry", "i'm fine. (i'm not)", "pet me. or don't. whatever." },
	night = { "the basement is quiet tonight", "do you hear that?", "something is under the floor", "don't open the door",
		"3am. perfect time for zoomies" },
	click = { "stop poking me", "that tickles", "ok that's enough", "i'm not an ATM", "😾", "again?!" },
	gerald = { "GERALD.", "not you again", "get out of my house, gerald", "HE'S EATING MY FOOD" },
	creepy = { "it's been so long", "i remember the others", "feed me", "you're not the first", "down there" },
}

-- the basement key: three rusty pieces (the note tells you to look)
Data.KEYS = { "key1", "key2", "key3" }
Data.KEY_HINTS = {
	key1 = "Larry coughed up something hard with that hairball...",
	key2 = "Something was stuffed deep in the couch cushions...",
	key3 = "Larry coughed it up after the Midnight Stew. Gross. Useful.",
}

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
	.. "He was here before me, and before the people before me.\n\n"
	.. "I hid the basement key. I broke it in three. He swallowed one piece, the couch has another, "
	.. "and the last... cook him something at midnight.\n\nDon't go down there.\n\n- the last owner"

-- the ledger in the basement
Data.LEDGER = "THE LARRY LEDGER\n\n1894 - Larry arrives. Eats the landlord's dinner.\n"
	.. "1952 - Larry. Same cat. Same yellow eyes. The owners say he never ages.\n"
	.. "1999 - Larry. They tried to give him away. He was home before they were.\n"
	.. "20?? - Larry. You.\n\nThe last page is scratched: 'HE GROWS WHEN FED. HE IS STILL GROWING.'"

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
