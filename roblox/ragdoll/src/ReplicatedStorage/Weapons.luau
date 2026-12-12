--!strict
-- Every weapon and tool: what it does, when you can buy it and what it costs. Pure data (the 3D models are in
-- WeaponModels). The server (Combat) uses the numbers; the client draws the shop and the hotbar from them.
--   damage: per hit (per pellet for the shotgun); knock: how hard it shoves (studs/s added at the hit)
--   kind:   melee | gun | grab | throw | rocket | gust | heal
--   hurt:   the kind of hit for the body model (Bones.KINDS)
--   power:  how deep it goes into a body, in studs of flesh (Anatomy.trace): a pistol round goes through a chest,
--           a pellet stops inside it, a blade only opens what's near the skin, a blow reaches what's under it

export type Weapon = {
	id: string,
	name: string,
	kind: string,
	hurt: string,
	level: number,
	price: number,
	cooldown: number,
	damage: number,
	knock: number,
	range: number,
	pellets: number?,
	spread: number?,
	radius: number?,
	fuse: number?,
	speed: number?,
	power: number?,
	blurb: string,
}

local LIST: { Weapon } = {
	{ id = "fists", name = "Fists", kind = "melee", hurt = "blunt", level = 1, price = 0, cooldown = 0.38, damage = 13,
		knock = 30, range = 5, blurb = "Jabs. Good for a stagger." },
	{ id = "grabber", name = "Grabber", kind = "grab", hurt = "blunt", level = 1, price = 0, cooldown = 0.35, damage = 0,
		knock = 115, range = 45, blurb = "Tap a dummy to grab it by whatever you hit. Tap again to throw." },
	{ id = "bat", name = "Bat", kind = "melee", hurt = "blunt", level = 1, price = 0, cooldown = 0.62, damage = 34,
		knock = 60, range = 6.5, blurb = "A wooden bat. Breaks arms and legs." },
	{ id = "pistol", name = "Pistol", kind = "gun", hurt = "bullet", level = 2, price = 150, cooldown = 0.26, damage = 30,
		knock = 22, range = 320, power = 3.2, blurb = "Hits where you tap. Headshots kill." },
	{ id = "medkit", name = "Medkit", kind = "heal", hurt = "blunt", level = 3, price = 120, cooldown = 1.0, damage = 0,
		knock = 0, range = 12, blurb = "Sets bones, stops bleeding. Brings knocked-out dummies back." },
	{ id = "sledge", name = "Sledgehammer", kind = "melee", hurt = "blunt", level = 4, price = 350, cooldown = 1.15,
		damage = 62, knock = 105, range = 7, blurb = "Slow and heavy. Sends them flying." },
	{ id = "grenade", name = "Grenade", kind = "throw", hurt = "blast", level = 5, price = 500, cooldown = 1.4, damage = 95,
		knock = 135, range = 18, radius = 18, fuse = 2.4, speed = 80, blurb = "Throw it where you tap. 2.4 second fuse." },
	{ id = "katana", name = "Katana", kind = "melee", hurt = "cut", level = 6, price = 700, cooldown = 0.5, damage = 30,
		knock = 26, range = 7, power = 0.45, blurb = "Fast cuts that bleed. Find an artery." },
	{ id = "shotgun", name = "Shotgun", kind = "gun", hurt = "bullet", level = 7, price = 900, cooldown = 0.95, damage = 14,
		knock = 11, range = 140, pellets = 8, spread = 4.5, power = 1.2, blurb = "Eight pellets. Brutal up close." },
	{ id = "gust", name = "Gust Cannon", kind = "gust", hurt = "impact", level = 9, price = 1400, cooldown = 1.0, damage = 4,
		knock = 135, range = 42, spread = 24, blurb = "A blast of air. Launches everything in front of you." },
	{ id = "rocket", name = "Rocket Launcher", kind = "rocket", hurt = "blast", level = 12, price = 2500, cooldown = 1.7,
		damage = 115, knock = 165, range = 600, radius = 17, speed = 150, blurb = "Self-explanatory." },
}

local BY_ID: { [string]: Weapon } = {}
for i, w in LIST do
	BY_ID[w.id] = w
end

return {
	LIST = LIST,
	BY_ID = BY_ID,
}
