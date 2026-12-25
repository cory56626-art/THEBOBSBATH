-- What JavaScript talks to. Gets the parts of the running half as functions, the place as text; gives back a table of
-- things to call.
local parts = ...
math.randomseed(20)
local T = parts.types()
local Json = parts.json()
local code = {}
local M: any = { vectorMeta = T.vectorMeta }
function M.give(n, f) code[n] = f end
local e, session, post, capture
local lines = {}
local function out(...)
	local t = {}
	for _, x in { ... } do table.insert(t, tostring(x)) end
	table.insert(lines, table.concat(t, " "))
end
function M.lines() local t = table.concat(lines, "\n") lines = {} return t end
function M.engine(place)
	M.make = parts.engine()(T, Json, place, function(n) return code[n] end)
end
function M.open(options, globals)
	options = Json.decode(options)
	options.print = out
	if options.w then options.view = T.Vector2.new(options.w, options.h) end
	e = M.make.open(options)
	M.e = e
	globals(e.base) -- everything the game's scripts expect to find lying about

end
function M.start(scene)
	local Screen = parts.screen()
	local Capture = parts.capture()(Screen)
	local Auto = parts.auto()(T.Vector3)
	local Pilot = parts.pilot()(T.Vector3, { around = parts.around(), moves = parts.moves(), fight = parts.fight(), guard = parts.guard(), report = parts.report(), map = parts.map() })
	local Session = parts.session()(Capture, Auto, T.Vector3, T.CFrame, Pilot)
	post = parts.post()(Json)
	session = Session.new(e, scene, out)
	capture = session.capture
	capture.rgb = Capture.rgb
	M.session = session
	return tostring(post.block), post.words
end
function M.scenes()
	local Session = parts.session()({}, {}, T.Vector3, T.CFrame)
	return Json.encode(Session.scenes)
end
function M.advance() return session:advance() end
function M.tick(n)
	for _ = 1, n or 1 do if session:tick() then return true end end
	return false
end
function M.say(text) return session:give(text) end
function M.busy() return session.pilot:busy() end
function M.frame(hud) return post.write(session:frame(hud), capture) end
function M.key(c, d) session:key(c, d) end
function M.mouse(x, y) session:mouse(x, y) end
function M.click(n, d) session:click(n, d) end
function M.touch(k, id, x, y) session:touch(k, id, x, y) end
function M.tap(label) return session:tap(label) end
function M.auto(on) session:drive(on) end
return M
