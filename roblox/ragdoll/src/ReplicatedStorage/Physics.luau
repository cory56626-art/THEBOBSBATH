--!strict
-- How heavy the world is. Gravity was 75 (floaty); bodies now fall faster and hit harder, like real ones.
-- Everything that was tuned at 75 (launch pads, the trampoline, the cannon, knock-backs, fall damage) scales by K so
-- a dummy still flies as high and a fall from the same height still hurts the same.
-- (tools/build_place.py writes the same number into the place file.)
local Physics = {}
Physics.GRAVITY = 120
Physics.K = math.sqrt(Physics.GRAVITY / 75)
return Physics
