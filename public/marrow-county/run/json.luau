-- JSON, there and back.
local Json = {}
local rawtype, getmt = type, getmetatable
local ESC = { ['"'] = '\\"', ["\\"] = "\\\\", ["\n"] = "\\n", ["\r"] = "\\r", ["\t"] = "\\t" }
local function esc(c) return ESC[c] or string.format("\\u%04x", string.byte(c)) end
local function str(s)
	if string.find(s, '[%c"\\]') then s = string.gsub(s, '[%c"\\]', esc) end
	return '"' .. s .. '"'
end
-- (an empty table could be either; under these names it's a list)
local LISTS = { kids = true, guis = true, add = true, gone = true, said = true, faults = true, lights = true, bodies = true, herd = true, bag = true, words = true, names = true }
local put
local function num(x)
	if x ~= x or x == math.huge or x == -math.huge then return "null" end
	return tostring(x)
end
function put(out, v)
	local t = rawtype(v)
	if t == "string" then out[#out + 1] = str(v)
	elseif t == "number" then out[#out + 1] = num(v)
	elseif t == "boolean" then out[#out + 1] = if v then "true" else "false"
	elseif t == "nil" then out[#out + 1] = "null"
	elseif t == "table" and getmt(v) == nil then
		local n = #v
		if n > 0 then
			out[#out + 1] = "["
			for i = 1, n do
				if i > 1 then out[#out + 1] = "," end
				put(out, v[i])
			end
			out[#out + 1] = "]"
		else
			out[#out + 1] = "{"
			local first = true
			for k, x in v do
				out[#out + 1] = (if first then "" else ",") .. str(tostring(k)) .. ":"
				first = false
				if LISTS[k] and rawtype(x) == "table" and next(x) == nil then out[#out + 1] = "[]" else put(out, x) end
			end
			out[#out + 1] = "}"
		end
	else
		error("can't write a " .. (if t == "table" then "thing with a metatable" else t) .. " as JSON", 0)
	end
end
function Json.encode(v) local out = {} put(out, v) return table.concat(out) end

local UN = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }
function Json.decode(s)
	local at = 1
	local find, sub, byte = string.find, string.sub, string.byte
	local value
	local function space() at = find(s, "[^ \t\r\n]", at) or #s + 1 end
	local function text()
		at += 1
		local from = at
		local parts = nil
		while true do
			local i = find(s, '["\\]', at)
			if not i then error("JSON: a string that never ends", 0) end
			if byte(s, i) == 34 then
				local last = sub(s, from, i - 1)
				at = i + 1
				if not parts then return last end
				parts[#parts + 1] = last
				return table.concat(parts)
			end
			parts = parts or {}
			parts[#parts + 1] = sub(s, from, i - 1)
			local c = sub(s, i + 1, i + 1)
			if c == "u" then
				local code = tonumber(sub(s, i + 2, i + 5), 16) or 63
				at = i + 6
				if code >= 0xD800 and code < 0xDC00 and sub(s, at, at + 1) == "\\u" then
					code = 0x10000 + (code - 0xD800) * 1024 + ((tonumber(sub(s, at + 2, at + 5), 16) or 0xDC00) - 0xDC00)
					at += 6
				end
				parts[#parts + 1] = utf8.char(code)
			else
				parts[#parts + 1] = UN[c] or c
				at = i + 2
			end
			from = at
		end
	end
	function value()
		space()
		local c = sub(s, at, at)
		if c == "{" then
			local o = {}
			at += 1
			space()
			if sub(s, at, at) == "}" then at += 1 return o end
			while true do
				space()
				local k = text()
				space()
				at += 1 -- the colon
				o[k] = value()
				space()
				local e = sub(s, at, at)
				at += 1
				if e == "}" then return o elseif e ~= "," then error("JSON: expected , or } at " .. at, 0) end
			end
		elseif c == "[" then
			local o, n = {}, 0
			at += 1
			space()
			if sub(s, at, at) == "]" then at += 1 return o end
			while true do
				n += 1
				o[n] = value()
				space()
				local e = sub(s, at, at)
				at += 1
				if e == "]" then return o elseif e ~= "," then error("JSON: expected , or ] at " .. at, 0) end
			end
		elseif c == '"' then return text()
		elseif sub(s, at, at + 3) == "true" then at += 4 return true
		elseif sub(s, at, at + 4) == "false" then at += 5 return false
		elseif sub(s, at, at + 3) == "null" then at += 4 return nil
		end
		local a, b = find(s, "^-?%d+%.?%d*[eE]?[+-]?%d*", at)
		if not a then error("JSON: nothing I know at " .. at, 0) end
		at = b + 1
		return tonumber(sub(s, a, b))
	end
	return value()
end
return Json
