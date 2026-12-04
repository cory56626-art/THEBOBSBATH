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
	return math.min(1.5, 0.72 + 0.04 * (level - 1)) -- a kitten at level 1, a big boy by level 20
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
	-- one-off furniture
	Yarn = { kind = "decor", name = "Yarn Ball", price = 200, icon = "🧶", desc = "Larry plays when bored. Happiness drops slower." },
	ScratchPost = { kind = "decor", name = "Scratching Post", price = 500, icon = "🪵", desc = "Saves your couch. No more fluff." },
	AutoLitter = { kind = "decor", name = "Self-Cleaning Litter Box", price = 900, icon = "🚽", desc = "The litter box cleans itself." },
	CatTree = { kind = "decor", name = "Cat Tree", price = 3500, income = 3, icon = "🌳", desc = "Larry's throne. +$3 bills every 4s." },
	LarryStatue = { kind = "decor", name = "Larry Statue", price = 25000, income = 15, icon = "🗿",
		desc = "A golden statue of Larry. He stares at it for hours. +$15 every 4s." },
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
Data.FOOD_SHOP = {
	{ title = "FOOD (goes to the PANTRY)", items = { "Kibble", "Tuna", "Salmon", "Catnip" } },
	{ title = "INGREDIENTS (cook on the STOVE)", items = { "Fish", "Milk", "Egg", "Flour", "Cheese", "MysteryMeat" } },
}
Data.STUFF = { "Yarn", "ScratchPost", "AutoLitter", "CatTree", "LarryStatue" }

-- upgrades with levels: each level costs more and does more
Data.UPGRADES = {
	Collar = { name = "Collar", icon = "📿", what = "Bigger bills", tiers = {
		{ name = "Red Collar", price = 150, click = 1, desc = "+$1 per bill" },
		{ name = "Golden Collar", price = 1500, click = 4, desc = "+$4 per bill" },
		{ name = "Diamond Collar", price = 9000, click = 12, desc = "+$12 per bill" },
		{ name = "Cosmic Collar", price = 45000, click = 32, desc = "+$32 per bill" },
	} },
	Bowl = { name = "Food Bowl", icon = "🥣", what = "Food goes further", tiers = {
		{ name = "Big Bowl", price = 1000, mult = 1.5, desc = "Food counts 1.5x" },
		{ name = "Golden Bowl", price = 5000, mult = 2, desc = "Food counts 2x" },
		{ name = "Diamond Bowl", price = 20000, mult = 3, desc = "Food counts 3x" },
	} },
	Bed = { name = "Larry's Bed", icon = "🛏️", what = "Better naps", tiers = {
		{ name = "Cozy Bed", price = 350, nap = 16, desc = "Naps: +16 happiness" },
		{ name = "Royal Bed", price = 4000, nap = 30, income = 2, desc = "Naps: +30, and +$2 every 4s" },
		{ name = "Cloud Bed", price = 25000, nap = 50, income = 8, desc = "Naps: +50, and +$8 every 4s" },
	} },
	MoneyPlant = { name = "Money Plant", icon = "🪴", what = "Grows bills when watered", tiers = {
		{ name = "Money Sprout", price = 750, every = 40, value = 12, desc = "$12 bill every 40s" },
		{ name = "Money Bush", price = 2500, every = 30, value = 20, desc = "$20 every 30s" },
		{ name = "Money Tree", price = 7000, every = 22, value = 35, desc = "$35 every 22s" },
		{ name = "Golden Money Tree", price = 18000, every = 16, value = 60, desc = "$60 every 16s" },
		{ name = "Money Forest", price = 45000, every = 10, value = 100, desc = "$100 every 10s" },
	} },
	LarryCam = { name = "Larry Cam", icon = "🎥", what = "Fans pay while he's happy", tiers = {
		{ name = "Webcam", price = 2000, income = 4, desc = "$4 every 4s" },
		{ name = "HD Camera", price = 6000, income = 10, desc = "$10 every 4s" },
		{ name = "Studio", price = 16000, income = 25, desc = "$25 every 4s" },
		{ name = "Famous", price = 40000, income = 60, desc = "$60 every 4s" },
		{ name = "Larry TV", price = 100000, income = 150, desc = "$150 every 4s" },
	} },
	Magnet = { name = "Money Magnet", icon = "🧲", what = "Grab bills from further away", tiers = {
		{ name = "Magnet", price = 2500, radius = 20, desc = "Pick up bills 20 studs away" },
		{ name = "Super Magnet", price = 8000, radius = 34, desc = "34 studs" },
		{ name = "Mega Magnet", price = 25000, radius = 70, desc = "The whole room" },
	} },
}
Data.UPGRADE_ORDER = { "Collar", "Bowl", "Bed", "MoneyPlant", "LarryCam", "Magnet" }

-- staff: they walk around and do the chores. Each level makes them faster and teaches them more.
Data.STAFF = {
	Grandma = { name = "Grandma Ruth", icon = "👵", hire = 600, upgrade = { 1500, 4000, 10000, 25000 }, speed = { 6, 7, 8.5, 10, 12 },
		does = { "Fills Larry's bowl from the pantry", "+ pets Larry when he's sad", "+ cleans up messes",
			"+ buys Kibble when the pantry runs out", "+ gives Larry treats. He adores her." } },
	MopBot = { name = "Mop-Bot 3000", icon = "🤖", hire = 900, upgrade = { 2000, 5000, 12000, 30000 }, speed = { 5, 7, 9, 11, 14 },
		does = { "Cleans up messes", "+ scoops the litter box", "+ waters the Money Plant", "+ moves twice as fast",
			"+ picks up bills for you" } },
	Butler = { name = "Sir Barnaby", icon = "🎩", hire = 2500, upgrade = { 6000, 15000, 35000, 80000 }, speed = { 6, 7.5, 9, 11, 13 },
		does = { "Picks up bills and hands them to you", "+ moves faster", "+ chases Gerald out",
			"+ answers the door (visitors, packages)", "+ bills he brings are worth 25% more" } },
}
Data.STAFF_ORDER = { "Grandma", "MopBot", "Butler" }

-- the calendar: a day lasts DAY_MINUTES real minutes; a month is DAYS_PER_MONTH days
Data.CALENDAR = {
	dayMinutes = 12,
	daysPerMonth = 4,
	months = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November",
		"December" },
	birthday = { month = 3, day = 2 }, -- Larry's birthday: March 2nd
	start = 6, -- new saves start on February 3rd (three days before his birthday)
}
Data.MONTHS = {
	{ name = "New Year", desc = "+25% on every bill", icon = "🎆" },
	{ name = "Love Month", desc = "Petting gives double happiness", icon = "💘" },
	{ name = "Spring", desc = "The Money Plant grows twice as fast", icon = "🌷" },
	{ name = "April Fools", desc = "Gerald visits more often (and drops more)", icon = "🤡" },
	{ name = "Flower Month", desc = "Happiness drops slower", icon = "🌸" },
	{ name = "Summer", desc = "Zoomies last twice as long", icon = "☀️" },
	{ name = "Fireworks", desc = "Fireworks outside at night. Events happen more often", icon = "🎇" },
	{ name = "Heatwave", desc = "Larry gets hungry faster. Watch him!", icon = "🥵" },
	{ name = "Back to School", desc = "Larry learns: +50% XP", icon = "📚" },
	{ name = "Spooky Month", desc = "Creepy things happen more often...", icon = "🎃" },
	{ name = "Feast Month", desc = "Home-cooked dishes are twice as good", icon = "🦃" },
	{ name = "Holidays", desc = "Snow outside, and a present every morning", icon = "🎄" },
}
function Data.dateOf(dayIndex: number): (number, number, number)
	local C = Data.CALENDAR
	local m = math.floor(dayIndex / C.daysPerMonth)
	return m % 12 + 1, dayIndex % C.daysPerMonth + 1, math.floor(m / 12) + 1 -- month, day of month, year
end

-- starvation: at 0 hunger Larry starts to swell... and then he pops
Data.STARVE = { seconds = 75 }

-- what to do next (guidance). target: where the arrow points
Data.QUESTS = {
	{ id = "click", text = "Tap Larry to make money", goal = 10, target = "Larry", reward = 10 },
	{ id = "collect", text = "Walk over the bills he drops to pick them up", goal = 10, target = "Bills", reward = 10 },
	{ id = "buyFood", text = "Go to the COMPUTER and buy Kibble", goal = 1, target = "Computer", reward = 10 },
	{ id = "take", text = "Take food from the PANTRY", goal = 1, target = "Pantry", reward = 5 },
	{ id = "pour", text = "Pour it into Larry's BOWL", goal = 1, target = "Bowl", reward = 15 },
	{ id = "pet", text = "Pet Larry (hold the prompt)", goal = 1, target = "Larry", reward = 10 },
	{ id = "scoop", text = "Scoop the LITTER BOX", goal = 1, target = "Litter", reward = 15 },
	{ id = "collar", text = "Buy Larry a Red Collar (Upgrades)", goal = 1, target = "Computer", reward = 25 },
	{ id = "hire", text = "Hire Grandma Ruth (Helpers)", goal = 1, target = "Computer", reward = 50 },
	{ id = "cook", text = "Cook something: put ingredients in the POT on the stove", goal = 1, target = "Stove", reward = 40 },
	{ id = "level5", text = "Raise Larry to level 5", goal = 5, target = "Larry", reward = 100 },
	{ id = "upgradeStaff", text = "Upgrade a helper to level 2", goal = 1, target = "Computer", reward = 150 },
	{ id = "plant", text = "Buy a Money Plant and water it", goal = 1, target = "Computer", reward = 150 },
	{ id = "birthday", text = "Celebrate Larry's birthday (see the CALENDAR)", goal = 1, target = "Calendar", reward = 300 },
	{ id = "note", text = "At night, something gets slipped under the BASEMENT door", goal = 1, target = "Basement", reward = 200 },
	{ id = "keys", text = "Find the 3 pieces of the basement key", goal = 3, target = "Basement", reward = 500 },
	{ id = "basement", text = "Open the basement...", goal = 1, target = "Basement", reward = 1000 },
}
-- things you can feed from the inventory bar (in this order)
-- what each item looks like as a physical object (pantry, hands, plates)
Data.LOOKS = {
	Kibble = { shape = "Block", size = Vector3.new(1.2, 1.6, 0.6), color = Color3.fromRGB(200, 120, 60), label = "KIBBLE" },
	Tuna = { shape = "Cylinder", size = Vector3.new(0.6, 0.9, 0.9), color = Color3.fromRGB(80, 140, 200), label = "TUNA" },
	Salmon = { shape = "Fish", size = Vector3.new(1.6, 0.5, 0.6), color = Color3.fromRGB(250, 140, 120) },
	Catnip = { shape = "Cylinder", size = Vector3.new(1.0, 0.8, 0.8), color = Color3.fromRGB(90, 190, 90), label = "NIP" },
	Fish = { shape = "Fish", size = Vector3.new(1.5, 0.45, 0.55), color = Color3.fromRGB(90, 150, 200) },
	Milk = { shape = "Block", size = Vector3.new(0.6, 1.2, 0.6), color = Color3.fromRGB(245, 245, 250), label = "MILK" },
	Egg = { shape = "Egg", size = Vector3.new(0.45, 0.6, 0.45), color = Color3.fromRGB(245, 235, 210) },
	Flour = { shape = "Block", size = Vector3.new(1.0, 1.2, 0.6), color = Color3.fromRGB(235, 225, 200), label = "FLOUR" },
	Cheese = { shape = "Wedge", size = Vector3.new(0.6, 0.6, 1.0), color = Color3.fromRGB(250, 210, 70) },
	MysteryMeat = { shape = "Block", size = Vector3.new(0.9, 0.6, 0.9), color = Color3.fromRGB(170, 60, 70), label = "?" },
	Fertilizer = { shape = "Block", size = Vector3.new(1.0, 1.2, 0.7), color = Color3.fromRGB(110, 80, 50), label = "💩" },
}
function Data.dishColor(name: string): Color3
	local c = { Milkshake = Color3.fromRGB(200, 220, 255), Pancakes = Color3.fromRGB(230, 170, 90), Omelette = Color3.fromRGB(250, 220, 100),
		FishPizza = Color3.fromRGB(230, 120, 70), NipLatte = Color3.fromRGB(150, 110, 80), CheesyMilk = Color3.fromRGB(250, 240, 180),
		MysteryPie = Color3.fromRGB(150, 60, 60), MidnightStew = Color3.fromRGB(60, 40, 80), WeirdSoup = Color3.fromRGB(120, 160, 90),
		BurntMush = Color3.fromRGB(40, 32, 28) }
	return c[name] or Color3.fromRGB(200, 200, 200)
end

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
Data.PLANT = { fertilized = 3, waterFor = 240, fertFor = 180 }

-- the starting state of a new save
Data.START = { money = 0, hunger = 75, happy = 75, litter = 10, bowl = 40, inv = { Kibble = 2, Fish = 1, Milk = 1 } }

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
