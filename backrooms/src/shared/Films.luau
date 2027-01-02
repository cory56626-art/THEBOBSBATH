--!strict
-- What your camcorder gets of the things that live here.  Nobody tells you: whenever one of them is in your picture, or after you, it is on the tape.  With NEED seconds of one
-- you have a whole tape of it, and the television in the office (Telly) plays it.  Watch it from beginning to end, and what there is to know about it is in your Tapes (client Shelf).
-- The films themselves, pictures and sound, are in Reels (made by tests/play/reel.luau and tools/reel.py).
local Reels = require(script.Parent.Reels)
local Films = {}
Films.NEED = 30 -- seconds
Films.ready = next(Reels) ~= nil -- there are films to show.  Without them nothing is recorded, and there are no pages for it in the menu
Films.list = { "him", "still", "friend" }
Films.FPS, Films.WIDE, Films.HIGH, Films.ACROSS, Films.DOWN = 12, 341, 256, 3, 4 -- pictures a second, how big one is, and how many of them are on a sheet
Films.LEAD, Films.TAIL = 1.6, 1 -- seconds of snow before it begins, and after it is over
Films.SLACK = 3 -- so many seconds of it you may miss: somebody has to look over their shoulder now and then

-- mark: what you would write on the tape yourself, before you know what it is
export type Facts = { name: string, mark: string, does: { string }, helps: { string } }
Films.facts = {
	him = { name = "Remainder", mark = "Tall guy", does = {
		"It can't hear you. It can't smell you. It only sees.",
		"It walks, stops, and turns its head. Once it has seen you, it runs.",
		"It runs a little faster than you. In a straight hallway it always wins.",
	}, helps = {
		"Get out of its sight: round a corner, and round another one.",
		"A shut door doesn't stop it. It goes straight through.",
		"Lights out and your flashlight off: it can walk right past you.",
		"It is too big for a crawl space.",
	} },
	still = { name = "Still Life", mark = "Office guy", does = {
		"It lives in the abandoned office, and it never leaves it.",
		"It stands at the far end of a room and smiles. It can stand there for a very long time.",
		"Zoom in on it and it knows. It starts out walking, and three seconds later it is a little faster than you.",
	}, helps = {
		"Don't zoom in on it.",
		"Once it comes, get out of the office. It stops in the doorway.",
		"Too far to the door? Get out of its sight. It looks for you, and then it gives up.",
	} },
	friend = { name = "The Familiar", mark = "Fake friend", does = {
		"It looks like a friend of yours. It walks like them, and it has a flashlight like theirs.",
		"It wants you to trust it: it crouches, it flicks its light, it runs when you run.",
		"When it has had enough, it turns its light off and stares at you.",
	}, helps = {
		"Say something to your friend. It never answers.",
		"When it stares at you, don't walk away. That is when it turns.",
		"It is too tall for a crawl space. Stay in there until it is gone.",
	} },
} :: { [string]: Facts }

-- how long a film is, in seconds, with the snow
function Films.long(kind: string): number return Films.LEAD + #Reels[kind].glow / Films.FPS + Films.TAIL end
-- which picture of it is on the glass after u seconds: 0 and up, or nil while there is only snow
function Films.frame(kind: string, u: number): number?
	local i = math.floor((u - Films.LEAD) * Films.FPS)
	return i >= 0 and i < #Reels[kind].glow and i or nil
end
return Films
