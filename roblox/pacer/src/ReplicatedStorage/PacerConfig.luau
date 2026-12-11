-- Tuning for THE PACER, shared by the server, the clients and the local tests.
-- Distances are studs. Roblox counts 1 stud = 0.28 m, so 1 mph = 1.6 studs/s.
local C = {}

C.SEED = 1107 -- Level 0's layout never changes, so what the Pacer learns about it stays true
C.CELL = 4 -- studs per grid cell
C.ROOMS = 11 -- Level 0 is ROOMS x ROOMS regions
C.WALL_H = 10.5

-- wanderers
C.WALK, C.SPRINT = 12, 24 -- 7.5 mph and 15 mph
C.STAMINA = 100
C.STAMINA_DRAIN, C.STAMINA_REGEN, C.REGEN_DELAY, C.RECOVER_AT = 20, 15, 0.9, 35
C.RESPAWN = 6

-- how far a noise carries (studs); a wall between muffles it to MUFFLE x
C.MUFFLE = 0.5
C.NOISE = { walk = 28, sprint = 85, land = 45, door = 60 }

-- the Pacer
C.MPH = 1.6
C.STAGES = { 10, 20, 30, 34 } -- mph: a chase starts at 10 and builds to 34
C.STAGE_AT = { 0, 1.8, 3.4, 5.0 } -- seconds of chasing before each stage
C.WANDER_SPEED = 10
C.STALK_SPEED = 9
C.SEARCH_SPEED = 16
C.ACCEL = 34 -- studs/s^2 while building speed
C.BRAKE = 110
C.LAT_ACCEL = 260 -- how hard it can turn at speed: corners slow it down
C.RADIUS = 1.4
C.HEIGHT = 7.4 -- 7'9" next to a ~5.6-stud Roblox wanderer: its bulb nearly brushes the ceiling
C.SIGHT = 115 -- the filament sees in any light
C.FOV = math.rad(68) -- half-angle
C.NEAR_SENSE = 5 -- this close it notices you even behind it
C.CATCH = 4
C.KILL_TIME = 2.6
C.CHECK_TIME = 1.1 -- seconds to pull a cabinet open
C.GIVE_UP = 32 -- seconds of searching without a trace before it goes back to wandering

-- the belief map: where it thinks each wanderer might be
C.BELIEF_HZ = 4
C.SEEN_KEEP = 0.03 -- a cell it can see but that is empty keeps this much of its weight

-- learning
C.HABIT_DECAY = 0.85 -- old habits fade by this much every session
C.SAVE_EVERY = 60

return C
