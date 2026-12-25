-- Hands each frame over to JavaScript through one block of memory: words and small things as JSON, places of things that
-- moved and of every bone as plain numbers.
return function(Json)
	local WORDS = 1048576 -- where the JSON starts; the numbers are before it
	local SIZE = 8388608
	local block = buffer.create(SIZE)
	local wf = buffer.writef32
	buffer.writestring(block, 0, "MARROW-COUNTY-FRAMES")
	local Post = { block = block, words = WORDS }
	local at = 0
	local function put(cf)
		local p, r, u, l = cf.Position, cf.XVector, cf.YVector, cf.ZVector
		local n = at
		wf(block, n, p.X) wf(block, n + 4, p.Y) wf(block, n + 8, p.Z)
		wf(block, n + 12, r.X) wf(block, n + 16, u.X) wf(block, n + 20, l.X)
		wf(block, n + 24, r.Y) wf(block, n + 28, u.Y) wf(block, n + 32, l.Y)
		wf(block, n + 36, r.Z) wf(block, n + 40, u.Z) wf(block, n + 44, l.Z)
		at = n + 48
	end
	local names
	local function walk(kids, from)
		local many = 0
		for _, b in kids do
			if b.ClassName == "Bone" then
				local w = from * b.CFrame * b.Transform
				put(w)
				many += 1
				if names then names[#names + 1] = b.Name end
				local below = b._kids
				if #below > 0 then many += walk(below, w) end
			end
		end
		return many
	end
	local told = {} -- what's been said about each body already
	-- gives back how long the JSON is, how many things moved, and how many bodies there are
	function Post.write(frame, capture)
		at = 0
		local moved = frame.moved
		for i = 1, #moved, 2 do
			wf(block, at, moved[i])
			at += 4
			put(moved[i + 1])
		end
		local bodies = {}
		local seen = {}
		for i, d in frame.rigs do
			local id = capture:id(d)
			seen[id] = true
			local was = told[id]
			names = if was then nil else {}
			wf(block, at, id)
			local head = at + 4
			at += 8
			local many = walk(d._kids, d.CFrame)
			wf(block, head, many)
			local kind, c = capture.who and capture.who[d] or capture:name(d), d.Color
			if not was or was.many ~= many or was.kind ~= kind or was.c ~= c then
				if not names then names = {} local keep = at walk(d._kids, d.CFrame) at = keep end
				told[id] = { many = many, kind = kind, c = c }
				bodies[#bodies + 1] = { id = id, kind = kind, look = capture:name(d), col = capture.rgb(c), s = { d.Size.X, d.Size.Y, d.Size.Z }, names = names }
			end
			names = nil
		end
		for id in told do if not seen[id] then told[id] = nil end end
		local n = #frame.rigs
		frame.rigs, frame.moved, frame.move, frame.bodies = nil, nil, nil, bodies
		local s = Json.encode(frame)
		if WORDS + #s > SIZE then error("a frame too long to hand over: " .. #s) end
		buffer.writestring(block, WORDS, s)
		return #s, #moved / 2, n
	end
	return Post
end
