// What Main.server.luau does on Roblox, for one person: moves Remainder with the game's own Brain, Roam, Ways and Mind, wakes you up, and ends a tape
'use strict'
const Server = post => {
	const Place = load('shared/Place'), Kill = load('shared/Kill'), Brain = load('server/Brain'), Roam = load('server/Roam'), Ways = load('server/Ways'), Spots = load('server/Spots'), Wet = load('shared/Wet'), Pools = load('shared/Pools'), Finds = load('shared/Finds'), Street = load('shared/Street')
	const random = new Random(), num = (a, b) => random.$NextNumber(0, a, b), int = (a, b) => random.$NextInteger(0, a, b), now = () => workspace.$GetServerTimeNow(), ME = 1, SQ = Place.$squares
	let first; do first = Place.$spot(int(12, SQ - 13), int(12, SQ - 13)); while (Place.$wet(first[1], first[2]))
	const him = Brain.$new(first[1], first[2], num(-3, 3), now(), random), roam = Roam.$new(random)
	const life = { tape: 0, awake: false, since: 0, moved: 0, door: 0 }, me = { x: 0, y: 0, z: 0, vx: 0, vz: 0 }
	const prints = [undefined]; let feet = Wet.$new(), beat = now()
	let away = true, count = him.$count, sent = 0, studied = false, ready = false
	const dist = (ax, az, bx, bz) => Math.hypot(ax - bx, az - bz)
	const hide = people => {
		let far = -1, x = him.$x, z = him.$z
		for (const i of [13, SQ - 14]) for (const j of [13, SQ - 14]) {
			let s = Place.$spot(i, j)
			while (Place.$wet(s[1], s[2])) s = Place.$spot(int(Math.max(0, i - 9), Math.min(SQ - 1, i + 9)), int(Math.max(0, j - 9), Math.min(SQ - 1, j + 9)))
			let d = Infinity; for (const p of people) d = Math.min(d, dist(p.x, p.z, s[1], s[2])); if (d > far) { far = d; x = s[1]; z = s[2] }
		}
		him.$x = x; him.$z = z
	}
	const told = () => { const at = him.$mode === 'catch' && him.$at || him; return { mode: him.$mode, since: him.$since, who: him.$who, from: him.$from, x: at.$x, z: at.$z, yaw: at.$yaw, count: him.$count, after: him.$why === 'done with you' || undefined } }
	const best = (pick, score) => { let b = -Infinity, at = first; for (let i = 0; i < 40; i++) { const s = pick(); if (!s || Place.$wet(s[1], s[2])) continue; const v = score(s) + num(0, 20); if (v > b) { b = v; at = s } } return at }
	const seen = s => Place.$clear(s[1], s[2], him.$x, him.$z) ? -100 : 0
	const bed = () => { const l = Place.$around(me.x, me.z, 50, 150); return best(() => l[int(1, R.len(l))], s => away ? num(0, 20) : Math.min(190, dist(s[1], s[2], him.$x, him.$z)) + 3 * seen(s)) }
	const start = () => { const at = best(() => { const s = Place.$spot(int(12, SQ - 13), int(12, SQ - 13)); return Street.$inside(s[1], s[2]) || Finds.$at(s[1], s[2]) ? null : s }, s => (away ? 0 : Math.min(dist(s[1], s[2], him.$x, him.$z), 190)) + seen(s)); if (away) hide([{ x: at[1], z: at[2] }]); return at }
	const send = (x, z, yaw, why) => { life.moved = now(); me.x = x; me.y = 0; me.z = z; post({ t: 'go', x, z, yaw, why }) }
	// the holes in the floor and the green light: where they take you
	const gone = t => {
		if (t - life.moved < 2) return
		if (Finds.$fell(me.x, me.y, me.z)) { const u = Finds.$green.$under; send(u[1], u[2], u[3], 'fell') }
		else if (me.y > -1 && Finds.$through(me.x, me.z)) { const l = Spots.$beyond, n = l.length - 1; life.door = (life.door + int(1, n - 1) - 1) % n + 1; const s = l[life.door]; send(s.$x, s.$z, s.$yaw, 'door') }
	}
	const wake = () => {
		const s = life.tape === 0 ? start() : bed(); life.tape++; life.since = now(); life.awake = true; feet = Wet.$new(); me.x = s[1]; me.z = s[2]
		if (life.tape === 1) roam.$spare(roam, ME, life.since + num(Roam.$QUIETEST, Roam.$QUIET))
		post({ t: 'woke', n: life.tape, x: s[1], z: s[2], yaw: num(-3, 3) })
	}
	const taken = () => {
		life.awake = false; const since = him.$since, plan = Kill.$plan(him.$at.$x, him.$at.$z, him.$at.$yaw, () => { })
		if (him.$mode === 'catch' && him.$since === since && !him.$plan_) him.$plan_ = plan
		setTimeout(wake, Math.max(0, since + plan.$done - now()) * 1000)
	}
	setInterval(() => {
		if (!ready) return
		const t = now(), people = [undefined]
		if (life.awake && t - life.since > 4) people.push(lua({ id: ME, x: me.x, z: me.z, speed: Math.hypot(me.vx, me.vz), vx: me.vx, vz: me.vz, wet: Place.$wet(me.x, me.z) }))
		while (prints.length > 1 && Wet.$shows(prints[1], t) <= 0) prints.splice(1, 1)
		if (life.awake) { gone(t); const p = R.one(Wet.$step(feet, t, t - beat, me.x, me.z, Pools.$floor(me.x, me.z))); if (p) { prints.push(p); post({ t: 'print', p: { x: p.$x, z: p.$z, yaw: p.$yaw, side: p.$side, t: p.$t, wet: p.$wet } }) } }
		beat = t; him.$prints = prints
		if (!studied) studied = Ways.$study(0.004)
		if (away) { him.$last = t; if (people.length > 1 && dist(me.x, me.z, him.$x, him.$z) < 260) hide([me]) } else him.$update(him, t, people)
		if (R.one(roam.$step(roam, him, t, people, 0.0015))) { away = true; hide([me]); him.$gone(him, him.$x, him.$z, t) }
		if (him.$count !== count) {
			count = him.$count
			if (away && him.$mode !== 'stand') away = false
			if (him.$mode === 'catch' && him.$who === ME) taken()
			post({ t: 'mode', info: told(), why: him.$why })
		}
		if (t - sent > 0.045) { sent = t; post({ t: 'where', p: [t, him.$x, him.$z, him.$yaw] }) }
	}, 1000 / 60)
	return m => {
		if (m.t === 'me') { if (now() - life.moved < .25) return; me.x = m.x; me.y = m.y; me.z = m.z; me.vx = m.vx; me.vz = m.vz }
		else if (m.t === 'hello') { while (!Ways.$warm(him.$x, him.$z, 0.1)); ready = true; post({ t: 'hello', info: told(), places: Spots.$list.slice(1).map(s => s.$name) }); wake() }
		else if (m.t === 'plan') post({ t: 'plan', key: m.key, plan: Kill.$plan(m.x, m.z, m.yaw, () => { }) })
		else if (m.t === 'go') { const s = Spots.$list[m.i]; if (!life.awake) return; if (s.$him) { roam.$spare(roam, ME, now()); return } const at = s.$x ? [0, s.$x, s.$z] : start(); send(at[1], at[2], s.$yaw) }
		else if (m.t === 'touch') {
			if (!life.awake || him.$mode !== 'run' || Place.$wet(me.x, me.z) || dist(me.x, me.z, him.$x, him.$z) > 11) return
			him.$catch(him, ME, m.x, m.z, m.yaw, now())
		}
		// for tests: put him somewhere, looking at you
		else if (m.t === 'here') { away = false; him.$elsewhere(him, m.x, m.z, now(), me.x, me.z) }
	}
}
