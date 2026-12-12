--!strict
-- Image ids for the game's own textures (made by tools/make_textures.py and uploaded by tools/upload_assets.py,
-- which rewrites this file). An empty id means "not uploaded yet": everything that uses one has a fallback.
return {
	marker = "rbxassetid://119243713267237", -- the black-and-yellow crash-test disc on a dummy's head and chest
	splat = { "rbxassetid://101174950483436", "rbxassetid://140331299272264", "rbxassetid://115577756523523", "rbxassetid://124200734144100" } :: { string }, -- blood splats on the ground and walls
	smear = "", -- a long splat for a body dragged along the floor
	wound = "", -- the mark a hit leaves on a dummy's skin
	crack = "", -- the "CRACK" burst that pops off a broken bone
}
