--!strict
-- Image ids for the game's own textures (made by tools/make_textures.py and uploaded by tools/upload_assets.py,
-- which rewrites this file). An empty id means "not uploaded yet": everything that uses one has a fallback.
return {
	marker = "rbxassetid://119243713267237", -- the black-and-yellow crash-test disc on a dummy's head and chest
	splat = { "rbxassetid://101174950483436", "rbxassetid://140331299272264", "rbxassetid://115577756523523", "rbxassetid://124200734144100" } :: { string }, -- blood splats on the ground and walls
	smear = "", -- a long splat for a body dragged along the floor
	wound = "", -- the mark a hit leaves on a dummy's skin
	crack = "", -- the "CRACK" burst that pops off a broken bone
	-- the map's surfaces: fence mesh, container siding, hazard stripes, dust puffs, oil stains, wall grime, skids
	map = {
		chainlink = "rbxassetid://108412493604968",
		corrugated = "rbxassetid://118483583132120",
		hazard = "rbxassetid://70733470331415",
		dust = "rbxassetid://72921498661930",
		oil = "rbxassetid://88076936231480",
		grime = "rbxassetid://131272833395802",
		skid = "rbxassetid://96559277777030",
	} :: { [string]: string },
	-- the skybox faces: a clear late-afternoon desert sky
	sky = {
		side = "rbxassetid://96176254934371",
		up = "rbxassetid://114902188496518",
		dn = "rbxassetid://77424993446175",
	} :: { [string]: string },
}
