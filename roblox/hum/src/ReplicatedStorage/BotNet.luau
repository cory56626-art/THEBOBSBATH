-- Packing bot positions for the wire: 9 bytes a bot, sent unreliably at a rate that depends on how far the bot is
-- from each player (near 10 Hz, mid ~3 Hz, far 1 Hz). Pure Luau (buffer library), tested in tests/.
--   header: f32 server time
--   per bot: u8 id, i16 x*64, i16 z*64, u8 yaw, u8 look-yaw offset, u8 speed*4, u8 flags

local BotNet = {}

BotNet.F = {
	CROUCH = 1, LIGHT = 2, SPRINT = 4, FROZEN = 8, EXHAUSTED = 16, AIM = 32, SCARED = 64, ACTION = 128,
}
local SIZE = 9
local TAU = math.pi * 2

local function toByte(a: number): number
	return math.floor(((a % TAU) / TAU) * 256 + 0.5) % 256
end

local function fromByte(b: number): number
	local a = b / 256 * TAU
	if a > math.pi then
		a -= TAU
	end
	return a
end

export type Snap = { id: number, x: number, z: number, yaw: number, look: number, speed: number, flags: number }

function BotNet.pack(t: number, list: { Snap }): buffer
	local b = buffer.create(4 + #list * SIZE)
	buffer.writef32(b, 0, t)
	for i, s in list do
		local o = 4 + (i - 1) * SIZE
		buffer.writeu8(b, o, s.id)
		buffer.writei16(b, o + 1, math.clamp(math.round(s.x * 64), -32768, 32767))
		buffer.writei16(b, o + 3, math.clamp(math.round(s.z * 64), -32768, 32767))
		buffer.writeu8(b, o + 5, toByte(s.yaw))
		buffer.writeu8(b, o + 6, toByte(s.look - s.yaw))
		buffer.writeu8(b, o + 7, math.clamp(math.round(s.speed * 4), 0, 255))
		buffer.writeu8(b, o + 8, s.flags)
	end
	return b
end

function BotNet.unpack(b: buffer): (number, { Snap })
	local t = buffer.readf32(b, 0)
	local list = {}
	local n = (buffer.len(b) - 4) // SIZE
	for i = 1, n do
		local o = 4 + (i - 1) * SIZE
		local yaw = fromByte(buffer.readu8(b, o + 5))
		table.insert(list, {
			id = buffer.readu8(b, o),
			x = buffer.readi16(b, o + 1) / 64,
			z = buffer.readi16(b, o + 3) / 64,
			yaw = yaw,
			look = yaw + fromByte(buffer.readu8(b, o + 6)),
			speed = buffer.readu8(b, o + 7) / 4,
			flags = buffer.readu8(b, o + 8),
		})
	end
	return t, list
end

-- how often (in sim ticks) a bot this far away is sent to a player
function BotNet.every(d: number): number
	if d < 60 then
		return 1
	elseif d < 140 then
		return 3
	end
	return 10
end

return BotNet
