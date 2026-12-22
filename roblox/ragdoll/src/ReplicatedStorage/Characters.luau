--!strict
-- Who the ragdolls are. Each one is a whole R15 body of its own (tools/dummies makes them, tools/bake_characters.py puts
-- them in the place file, ServerStorage.Characters at run time). This list says what they're called, what colours their
-- plastic comes in, and what they're made of: stuff decides weight, bounce and what comes off them when they're hit.

export type Stuff = {
	mass: number, -- times a normal body's
	bounce: number,
	friction: number,
	stiff: number, -- how strongly its joints hold (1 = a person)
	bits: string, -- what comes off it when it's hit (Fx): "blood", "bone", "goo", "spark", "wood", "crumb", "snow", "straw", "jelly"
	tough: number?, -- damage it takes (1 = normal)
}
export type Character = {
	title: string,
	tints: { string }, -- the first one is the default; the skin plastic, seen where the texture is see-through
	stuff: string,
	job: string?, -- the crew job this outfit belongs to
	persona: string?, -- a temper of its own
	clear: number?, -- see-through (gummy)
	glow: { mask: number, tint: string, strength: number }?,
	festive: boolean?,
	hello: { string }?, -- things it says
}

local Characters = {}

local SKIN = { "#f0c428", "#c8c4bc", "#e8b48c", "#c98f5e", "#d9a066", "#b07a50", "#7d5540", "#8fb0cf", "#e8dcc8" }

Characters.STUFF = {
	rubber = { mass = 1, bounce = 0.05, friction = 0.6, stiff = 1, bits = "blood" },
	bone = { mass = 0.5, bounce = 0.16, friction = 0.45, stiff = 0.7, bits = "bone", tough = 1.15 },
	rot = { mass = 0.95, bounce = 0.03, friction = 0.7, stiff = 0.75, bits = "goo", tough = 0.8 },
	metal = { mass = 1.9, bounce = 0.05, friction = 0.4, stiff = 1.7, bits = "spark", tough = 0.6 },
	suit = { mass = 1.15, bounce = 0.12, friction = 0.6, stiff = 1, bits = "blood", tough = 0.85 },
	wood = { mass = 0.75, bounce = 0.2, friction = 0.5, stiff = 0.85, bits = "wood" },
	cookie = { mass = 0.7, bounce = 0.02, friction = 0.8, stiff = 0.9, bits = "crumb", tough = 1.25 },
	snow = { mass = 0.85, bounce = 0, friction = 0.35, stiff = 0.8, bits = "snow", tough = 1.2 },
	straw = { mass = 0.45, bounce = 0.1, friction = 0.8, stiff = 0.45, bits = "straw", tough = 0.9 },
	jelly = { mass = 1.05, bounce = 0.78, friction = 0.9, stiff = 0.5, bits = "jelly", tough = 0.55 },
} :: { [string]: Stuff }

Characters.LIST = {
	crash = { title = "Crash Dummy", tints = { "#f0c428", "#ec7824", "#c4c6cc", "#6a8cb4", "#e8e2d2" }, stuff = "rubber" },
	scout = { title = "Scout", tints = SKIN, stuff = "rubber", job = "Scout" },
	courier = { title = "Courier", tints = SKIN, stuff = "rubber", job = "Courier" },
	barista = { title = "Barista", tints = SKIN, stuff = "rubber", job = "Barista" },
	clerk = { title = "Clerk", tints = SKIN, stuff = "rubber", job = "Clerk" },
	mechanic = { title = "Mechanic", tints = SKIN, stuff = "rubber", job = "Mechanic" },
	engineer = { title = "Engineer", tints = SKIN, stuff = "rubber", job = "Engineer" },
	porter = { title = "Porter", tints = SKIN, stuff = "rubber", job = "Porter" },
	driver = { title = "Driver", tints = SKIN, stuff = "rubber", job = "Driver" },
	inspector = { title = "Inspector", tints = SKIN, stuff = "rubber", job = "Inspector" },
	spotter = { title = "Spotter", tints = SKIN, stuff = "rubber", job = "Spotter" },
	skeleton = { title = "Skeleton", tints = { "#e9dfc3" }, stuff = "bone", persona = "scared",
		glow = { mask = 139019812829538, tint = "#9dffb0", strength = 3 },
		hello = { "I have no body to talk to.", "Rattled? Me?", "Bone to be wild." } },
	zombie = { title = "Zombie", tints = { "#8b9b74" }, stuff = "rot", persona = "angry",
		hello = { "Braaains. Or a sandwich.", "I died at my desk.", "Mondays, right?" } },
	robot = { title = "Robot", tints = { "#b9c2cc", "#d8dde2", "#d9a03a" }, stuff = "metal", persona = "calm",
		glow = { mask = 77506787446807, tint = "#5fe8ff", strength = 3 },
		hello = { "I am not a toaster.", "Beep. Politely.", "Pain not found." } },
	astronaut = { title = "Astronaut", tints = SKIN, stuff = "suit",
		glow = { mask = 88615648343523, tint = "#fff2c8", strength = 2 },
		hello = { "Is this Mars?", "Ground control, I fell over.", "It isn't a jetpack." } },
	wooden = { title = "Wooden Dummy", tints = { "#d6a565", "#b9834a", "#8c5e38" }, stuff = "wood",
		hello = { "Knock on wood.", "I'm a bit stiff today.", "Splinters. Everywhere." } },
	gingerbread = { title = "Gingerbread", tints = { "#b8722f" }, stuff = "cookie", festive = true,
		hello = { "Not the milk!", "I'm on the edge of crumbling.", "Smells like me." } },
	snowman = { title = "Snowman", tints = { "#f4f8fd" }, stuff = "snow", festive = true,
		hello = { "Is it hot out here?", "Chill, everyone.", "Who took my carrot?" } },
	santa = { title = "Santa", tints = SKIN, stuff = "suit", festive = true, persona = "calm",
		hello = { "Ho ho... ow.", "You're on the list now.", "The sleigh is insured." } },
	scarecrow = { title = "Scarecrow", tints = { "#c9a870" }, stuff = "straw",
		hello = { "Outstanding in my field.", "The crows started it.", "That's the last straw." } },
	gummy = { title = "Gummy", tints = { "#ff3b5c", "#ff9a1f", "#ffd21f", "#4fd64a", "#3fa9ff", "#b05cff" }, stuff = "jelly", clear = 0.22,
		hello = { "Boing.", "Please don't lick me.", "I bounce back." } },
} :: { [string]: Character }

-- the order menus list them in
Characters.ORDER = { "crash", "skeleton", "zombie", "robot", "astronaut", "wooden", "gummy", "gingerbread", "snowman", "santa",
	"scarecrow", "scout", "courier", "barista", "clerk", "mechanic", "engineer", "porter", "driver", "inspector", "spotter" }

Characters.BY_JOB = {} :: { [string]: string }
Characters.SPECIALS = {} :: { string }
for _, key in Characters.ORDER do
	local c = Characters.LIST[key]
	if c.job then
		Characters.BY_JOB[c.job] = key
	else
		table.insert(Characters.SPECIALS, key)
	end
end

function Characters.stuff(key: string?): Stuff
	local c = key and Characters.LIST[key]
	return Characters.STUFF[c and c.stuff or "rubber"]
end

return Characters
