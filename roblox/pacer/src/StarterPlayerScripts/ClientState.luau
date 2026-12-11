-- State shared between this player's client scripts.
return {
	stamina = 100,
	winded = false,
	sprinting = false,
	hidden = false,
	dead = false,
	pacerPos = nil :: Vector3?,
	pacerDist = math.huge,
	pacerState = "wander",
	pacerStage = 0,
	pacerSilent = false,
	pacerLook = 0,
	bulbPos = nil :: Vector3?,
	pacerModel = nil :: Model?,
	pacerSees = false, -- a clear line between you and its bulb, and you're in front of it
	shake = 0, -- camera shake to add this frame (footsteps, slams)
}
