--!strict
-- One short-term memory per dummy. Only numeric IDs persist, never removed rigs or player instances.
local Mind = {}
local traits = { "Curious", "Loyal", "Cautious", "Friendly" }

export type Memory = {
	id: number, trait: string, friend: number?, candidate: number?, since: number,
	lastSeen: number, helper: number?, gratefulUntil: number, event: any?, eventUntil: number,
}

function Mind.new(id: number): Memory
	return {
		id = id, trait = traits[(id-1)%#traits+1], friend = nil, candidate = nil,
		since = 0, lastSeen = 0, helper = nil, gratefulUntil = 0, event = nil, eventUntil = 0,
	}
end

-- A bond requires time together, and is always mutual. Called once per pair, in ID order.
function Mind.meet(a: Memory, b: Memory, now: number): boolean
	if a.friend or b.friend then return false end
	if a.candidate ~= b.id or b.candidate ~= a.id or now-a.lastSeen > 1.5 then
		a.candidate, b.candidate = b.id, a.id
		a.since, b.since = now, now
	end
	a.lastSeen, b.lastSeen = now, now
	local delay = if a.trait == "Friendly" or b.trait == "Friendly" then 1.5 else 2.5
	if now-a.since < delay then return false end
	a.friend, b.friend = b.id, a.id
	a.candidate, b.candidate = nil, nil
	return true
end

function Mind.forget(a: Memory)
	a.friend, a.candidate = nil, nil
end

function Mind.helped(a: Memory, id: number, now: number)
	a.helper = id
	a.gratefulUntil = now + (if a.trait == "Friendly" then 55 else 30)
end

function Mind.notice(a: Memory, pos: any, now: number)
	a.event, a.eventUntil = pos, now + (if a.trait == "Curious" then 8 else 5)
end

function Mind.choose(a: Memory, now: number, eventDistance: number, buddyDistance: number,
	buddyDown: boolean, helperDistance: number): string
	if now >= a.eventUntil then a.event = nil end
	if now >= a.gratefulUntil then a.helper = nil end
	if a.event and (a.trait == "Cautious" or eventDistance < 7) and eventDistance < 23 then return "Startled" end
	if a.friend and buddyDown and buddyDistance < (if a.trait == "Loyal" then 66 else 36) then return "Checking in" end
	if a.event and a.trait == "Curious" then return "Investigating" end
	if a.helper and helperDistance < 36 then return "Grateful" end
	if a.friend and buddyDistance > 13 and buddyDistance < 55 then return "Catching up" end
	if a.event then return "Watching" end
	return "Exploring"
end

return Mind
