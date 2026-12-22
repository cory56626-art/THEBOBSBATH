--!strict
-- What comes off a dummy when it's hit, and what the hit leaves on it: blood from a person, sparks from a robot, crumbs
-- from a gingerbread man, straw from a scarecrow (Characters.STUFF says who is made of what).
local RS = game:GetService("ReplicatedStorage")
local Characters = require(RS:WaitForChild("Characters"))

local Bits = {}

export type Look = {
	color: Color3, -- what flies off
	material: Enum.Material,
	chip: boolean, -- solid bits that tumble and bounce (else drops that splat)
	size: number, -- times a drop's
	long: number, -- how stretched each bit is
	splat: Color3?, -- the stain a drop leaves
	clear: number, -- how see-through
	drips: boolean, -- it leaks from its wounds
	mark: Color3, -- a hole or a cut in it
	core: Color3, -- the middle of a hole
	hot: Color3?, -- the core glows this colour for a moment
	bruise: Color3, -- where a blow landed
	sounds: { string }?, -- what a hit on it sounds like (the "Stuff" sheet), over the usual thump
}

local rgb = Color3.fromRGB
local M = Enum.Material
local LOOKS: { [string]: Look } = {
	blood = { color = rgb(112, 6, 10), material = M.Glass, chip = false, size = 1, long = 1.6, splat = rgb(112, 6, 10), clear = 0.05,
		drips = true, mark = rgb(104, 8, 12), core = rgb(30, 3, 5), bruise = rgb(84, 38, 74) },
	bone = { color = rgb(230, 219, 190), material = M.SmoothPlastic, chip = true, size = 0.9, long = 1.9, clear = 0,
		drips = false, mark = rgb(128, 112, 84), core = rgb(28, 24, 20), bruise = rgb(166, 148, 116), sounds = { "Bone1", "Bone2" } },
	goo = { color = rgb(78, 104, 38), material = M.Glass, chip = false, size = 1.15, long = 1.3, splat = rgb(70, 94, 36), clear = 0.05,
		drips = true, mark = rgb(74, 86, 36), core = rgb(26, 30, 14), bruise = rgb(66, 70, 48), sounds = { "Goo1", "Goo2" } },
	spark = { color = rgb(255, 196, 96), material = M.Neon, chip = true, size = 0.55, long = 3, clear = 0,
		drips = false, mark = rgb(48, 50, 56), core = rgb(20, 20, 24), hot = rgb(255, 130, 40), bruise = rgb(84, 88, 96),
		sounds = { "Metal1", "Metal2" } },
	wood = { color = rgb(224, 188, 128), material = M.Wood, chip = true, size = 0.8, long = 3.6, clear = 0,
		drips = false, mark = rgb(232, 200, 146), core = rgb(66, 42, 24), bruise = rgb(120, 82, 50), sounds = { "Wood1", "Wood2" } },
	crumb = { color = rgb(196, 134, 72), material = M.Sand, chip = true, size = 1.15, long = 1.1, clear = 0,
		drips = false, mark = rgb(214, 156, 94), core = rgb(98, 56, 26), bruise = rgb(126, 76, 38), sounds = { "Crumb1", "Crumb2" } },
	snow = { color = rgb(240, 246, 253), material = M.SmoothPlastic, chip = true, size = 1.2, long = 1, clear = 0,
		drips = false, mark = rgb(208, 222, 238), core = rgb(134, 156, 184), bruise = rgb(200, 214, 232), sounds = { "Snow1", "Snow2" } },
	straw = { color = rgb(228, 194, 108), material = M.SmoothPlastic, chip = true, size = 0.5, long = 9, clear = 0,
		drips = false, mark = rgb(222, 188, 104), core = rgb(94, 70, 34), bruise = rgb(156, 126, 74), sounds = { "Straw1", "Straw2" } },
	jelly = { color = rgb(255, 90, 110), material = M.Glass, chip = false, size = 1.3, long = 1.1, splat = rgb(255, 90, 110), clear = 0.3,
		drips = false, mark = rgb(190, 40, 60), core = rgb(120, 20, 36), bruise = rgb(200, 60, 80), sounds = { "Jelly1", "Jelly2" } },
}
Bits.BLOOD = LOOKS.blood

local cache: { [Model]: Look } = {}

function Bits.of(model: Model?): Look
	if not model then
		return LOOKS.blood
	end
	local known = cache[model]
	if known then
		return known
	end
	local key = model:GetAttribute("Character")
	local look = LOOKS[Characters.stuff(if type(key) == "string" then key else nil).bits] or LOOKS.blood
	if look == LOOKS.jelly then
		-- jelly is the colour of the jelly
		local body = model:FindFirstChild("UpperTorso")
		local c = if body and body:IsA("BasePart") then body.Color else look.color
		look = table.clone(look)
		look.color, look.splat = c, c
		look.mark, look.core, look.bruise = c:Lerp(rgb(20, 0, 10), 0.35), c:Lerp(rgb(20, 0, 10), 0.6), c:Lerp(rgb(20, 0, 10), 0.25)
	end
	cache[model] = look
	model.Destroying:Once(function()
		cache[model] = nil
	end)
	return look
end

return Bits
