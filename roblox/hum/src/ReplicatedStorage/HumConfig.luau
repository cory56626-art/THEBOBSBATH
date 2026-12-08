-- Tuning for THE HUM, shared by server, clients and tests.
local C = {}

C.LEVEL_NAME = "The Yellow Rooms"

-- survivors (players and bots)
C.WALK, C.SPRINT, C.CROUCH, C.WINDED = 13, 21, 7, 9
C.STAMINA = 100
C.STAMINA_DRAIN, C.STAMINA_REGEN, C.REGEN_DELAY, C.RECOVER_AT = 15, 20, 0.8, 30
C.CATCH_PROTECT = 8 -- seconds of safety after waking up somewhere else

-- how loud things are: the radius in studs they can be heard from (walls muffle to MUFFLE x)
C.MUFFLE = 0.55
C.NOISE = {
	walk = 22, run = 52, crouch = 4, wetMul = 1.8,
	shutter = 16, flashlight = 7, voice = 45, shout = 75,
	click = 70, wheeze = 85, thump = 60, creak = 18, bang = 140,
}

-- seeing: how far a body can be made out
C.SEE_LIT, C.SEE_DARK, C.SEE_BEAM = 75, 13, 95
C.FOV_PLAYER = math.rad(50) -- half-angle of a player's camera view (landscape phones)
C.FOV_BOT = math.rad(62)

-- photos
C.PHOTO_RANGE = 45
C.PHOTO_COOLDOWN = 1.1

-- bots
C.BOT_FILL = 10 -- bots fill the server to this many people
C.BOT_MIN = 3 -- and at least this many stay
C.SIM_HZ = 10

-- entities
C.ENTITY_PER = 4 -- one entity per this many survivors (bots count), at least one
C.ENTITY_RETURN_AFTER = 60 -- seconds before an entity can turn back
C.CHASED_LOCK = 6 -- can't become an entity within this many seconds of being chased
C.CATCH_RANGE = 4.6
C.BOT_ENTITY_AFTER = 150 -- a bot may become an entity after this long with none around
C.BOT_ENTITY_TIME = { 150, 300 }

C.ENTITIES = {
	Pose = {
		name = "The Pose",
		blurb = "A faceless display figure. It can only move while nobody is looking at it.",
		speed = 22, radius = 1.4, height = 7.6, catchRange = 4.4,
		abilities = {
			{ id = "Blink", key = "Q", label = "BLINK", cooldown = 9, text = "Jump a short way forward while unseen." },
			{ id = "Lights", key = "E", label = "LIGHTS OUT", cooldown = 26, text = "Kill the lights around you for 7 s." },
		},
	},
	Listener = {
		name = "The Listener",
		blurb = "Nearly blind. It hunts by sound: footsteps, shutters, voices, splashes.",
		speed = 15, radius = 1.5, height = 9, catchRange = 5, sight = 11,
		abilities = {
			{ id = "Click", key = "Q", label = "CLICK", cooldown = 4, text = "A sonar click: see the walls and anyone near. They hear it too." },
			{ id = "Hush", key = "E", label = "HUSH", cooldown = 1, text = "Creep silently (slow)." },
			{ id = "Lunge", key = "R", label = "LUNGE", cooldown = 7, text = "A fast pounce for one second." },
		},
	},
	Pacer = {
		name = "The Pacer",
		blurb = "Much faster than you in a sprint, then it has to stop and wheeze.",
		speed = 13, sprint = 31, stamina = 4.5, exhausted = 3.5, radius = 1.4, height = 8.2, catchRange = 4.6,
		abilities = {
			{ id = "Sprint", key = "Shift", label = "SPRINT", cooldown = 0, text = "Run flat out until you're winded." },
			{ id = "Wind", key = "E", label = "2ND WIND", cooldown = 30, text = "Refill most of your stamina." },
		},
	},
}
C.ENTITY_ORDER = { "Pose", "Listener", "Pacer" }

return C
