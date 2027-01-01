// The page's Main.client.luau: your thumbs, your eyes, and the game's own files doing the rest
'use strict'
const $ = s => document.querySelector(s), one = R.one, all = R.all
const now = () => workspace.$GetServerTimeNow(), clock = () => performance.now() / 1000
const post = {}, waiting = [], plans = new Map()
class Later { constructor(key, m) { this.key = key; this.m = m } }

const crew = (what, shapes) => { // a helper in the background, or here if the browser won't have one
	try { const w = new Worker('worker.js'); w.postMessage({ t: 'be', what, shapes }); return { post: m => w.postMessage(m), on: f => { w.onmessage = e => f(e.data) }, w } }
	catch (e) { let f = () => { }, run = null; return { post: m => setTimeout(() => { run = run || (what === 'server' ? Server(o => setTimeout(() => f(o))) : (b => q => f(b(q.px, q.pz)[0]))(Baker(shapes))); run(m) }), on: g => { f = g } } }
}

const start = async () => {
	const say = $('#say'), draw = Draw($('canvas')), touch = matchMedia('(pointer: coarse)').matches || 'ontouchstart' in window
	document.body.classList.toggle('touch', touch)
	const server = crew('server'), shapes = Object.assign({}, ...await Promise.all(['street.json', 'finds.json', 'doors.json'].map(f => fetch(f).then(r => r.json())))); for (const k in shapes) if (shapes[k].of) shapes[k] = { ...shapes[shapes[k].of], ...shapes[k] }
	const baker = crew('baker', shapes)
	const NAMES = ['run', 'walk', 'prowl', 'slam', 'tread', 'scream', 'kill', 'drag', 'stomp', 'hum', 'drop']
	const Assets = load('shared/Assets'); for (const n of NAMES) Sounds.byId[Assets['$' + n]] = n
	let done = 0; const step = p => p.then(v => { done++; say.style.setProperty('--d', done / (NAMES.length + 2)); return v })
	const [bones, skin] = await Promise.all([step(fetch('bones.json').then(r => r.json())), step(fetch('body.bin').then(r => r.arrayBuffer())), ...NAMES.map(n => step(fetch('s/' + n + '.wav').then(r => r.arrayBuffer()).then(b => Sounds.load(n, b))))])

	// the game's own files
	const Place = load('shared/Place'), Pools = load('shared/Pools'), Street = load('shared/Street'), Finds = load('shared/Finds'), Rooms = load('shared/Rooms'), Kill = load('shared/Kill'), Pace = load('shared/Pace'), Clip = load('shared/Clip')
	Kill.$plan = (x, z, yaw) => { const key = [x, z, yaw].join(); if (plans.has(key)) return plans.get(key); throw new Later(key, { t: 'plan', key, x, z, yaw }) }
	G.$task.$spawn = f => { try { f() } catch (e) { if (!(e instanceof Later)) throw e; waiting.push([e.key, f]); server.post(e.m) } }
	const cam = { $CFrame: CFrame.$new(), $FieldOfView: 66, $CameraType: G.$Enum.$CameraType.$Custom }; workspace.$CurrentCamera = cam
	const Him = load('client/Him'), Eyes = load('client/Eyes'), Ears = load('client/Ears'), Body = load('client/Body'), Limp = load('client/Limp'), Wet = load('shared/Wet'), Gait = load('shared/Gait')
	{ const t = new Inst('MeshPart'); t.$Name = 'Torch'; t.$CFrame = ONE; R.stock.Torch = t }
	const Feet = load('client/Feet'), Torch = load('client/Torch'), Lean = load('client/Lean')
	const cf = a => new CF(...a), model = new Inst('Model'), rootPart = new Inst('Part'); rootPart.$Name = 'RootPart'; rootPart.$CFrame = ONE; rootPart.$Parent = model
	{ const made = {}; const make = n => { if (n === 'RootPart') return rootPart; if (made[n]) return made[n]; const b = new Inst('Bone'); b.$Name = n; b.$CFrame = cf(bones[n].cf); b.$Transform = ONE; b.$Parent = make(bones[n].parent); return made[n] = b }; for (const n in bones) make(n) }
	Him.$load(model); draw.skin(skin); Ears.$load(rootPart); Feet.$load(); Torch.$load(undefined, on => $('#torch').classList.toggle('on', on), () => true, () => { })
	const N = Clip.$bones.length - 1, bone = [], up = [], undo = []
	for (let i = 1; i <= N; i++) { const b = rootPart.$FindFirstChild(rootPart, Clip.$bones[i], true); bone.push(b); up.push(Clip.$bones.indexOf(b.$Parent.$Name, 1) - 1); const w = cf(bones[Clip.$bones[i]].world); undo.push(w.$Inverse(w)) }
	const baseCF = cf(bones.Root.cf), world = []
	const poseHim = () => { const r = rootPart.$CFrame.mul(baseCF); for (let i = 0; i < N; i++) { const l = bone[i].$CFrame.mul(bone[i].$Transform); world[i] = (up[i] < 0 ? r : world[up[i]]).mul(l); draw.pose(i, world[i].mul(undo[i])) } }

	// you: a plain R6 body
	const person = new Inst('Model'), human = new Inst('Humanoid'), parts = {}; person.$Name = 'Me'; human.$Parent = person
	for (const [n, s, at, c] of [['HumanoidRootPart', [2, 2, 1], [0, 0, 0]], ['Torso', [2, 2, 1], [0, 0, 0], [.20, .20, .22]], ['Head', [2, 1, 1], [0, 1.5, 0], [.40, .39, .38]], ['Left Arm', [1, 2, 1], [-1.5, 0, 0], [.17, .17, .187]], ['Right Arm', [1, 2, 1], [1.5, 0, 0], [.17, .17, .187]], ['Left Leg', [1, 2, 1], [-.5, -2, 0], [.13, .13, .15]], ['Right Leg', [1, 2, 1], [.5, -2, 0], [.13, .13, .15]]]) { const p = new Inst('Part'); p.$Name = n; p.$Size = v3(...s); p.$Color = c; if (!c) p.$Transparency = 1; p.$CFrame = CFrame.$new(...at); p.$Parent = person; parts[n] = p }
	person.$Parent = workspace
	const me = { x: 720, z: 720, y: 0, yaw: 0, pitch: 0, vx: 0, vz: 0, speed: Pace.$walk, stride: 0, run: 0, press: false, shift: false, still: 0 }
	const stand = () => { const c = CFrame.$new(me.x, me.y + 3, me.z).mul(CFrame.$Angles(0, me.yaw, 0)), o = parts.HumanoidRootPart.$CFrame, k = o.$Inverse(o); for (const n in parts) if (n !== 'HumanoidRootPart') parts[n].$CFrame = c.mul(k.mul(parts[n].$CFrame)); parts.HumanoidRootPart.$CFrame = c }

	// the floor of the pool rooms, step by step, and the wells nobody falls into
	const floors = new Map(), S = 144
	const floorOf = (px, pz) => {
		const k = px * 10 + pz; let f = floors.get(k); if (f) return f
		f = { h: new Float32Array(96 * 96), rims: [] }; const X = px * S, Z = pz * S
		for (const b of Pools.$solids(px, pz).slice(1)) if (b.$kind === 'floor') { for (let i = Math.max(0, Math.round((b[1] - X) / 1.5)); i < Math.min(96, Math.round((b[3] - X) / 1.5)); i++) for (let j = Math.max(0, Math.round((b[2] - Z) / 1.5)); j < Math.min(96, Math.round((b[4] - Z) / 1.5)); j++) f.h[i * 96 + j] = b.$y1 } else if (b.$kind === 'rim') f.rims.push(b)
		floors.set(k, f); return f
	}
	const ground = (x, z) => { const px = Math.floor(x / S), pz = Math.floor(z / S); if (!Pools.$of(px, pz)) return 0; const f = floorOf(px, pz); return f.h[Math.floor((x - px * S) / 1.5) * 96 + Math.floor((z - pz * S) / 1.5)] }
	const push = (x, z) => {
		for (let n = 0; n < 2; n++) {
			[x, z] = all(Place.$push(x, z, 1.02)); const px = Math.floor(x / S), pz = Math.floor(z / S)
			if (Pools.$of(px, pz)) for (const b of floorOf(px, pz).rims) { const cx = Math.min(Math.max(x, b[1]), b[3]), cz = Math.min(Math.max(z, b[2]), b[4]), d = Math.hypot(x - cx, z - cz); if (d < 1.02 && d > 1e-4) { x = cx + (x - cx) / d * 1.02; z = cz + (z - cz) / d * 1.02 } }
		}
		return [x, z]
	}

	// pieces of the building come and go around you
	let asked = 0, wanted = []; const MOST = 32, inWork = new Set()
	const reach = (k, x, z) => { const px = Math.floor(k / 10) * S, pz = k % 10 * S; return Math.hypot(Math.max(px - x, 0, x - px - S), Math.max(pz - z, 0, z - pz - S)) }
	const around = (x, z) => {
		wanted = []; for (let k = 0; k < 100; k++) { const d = reach(k, x, z); if (d < 300) { if (!draw.pieces.has(k) && !inWork.has(k)) wanted.push([d, k]) } else if (d > 400 && draw.pieces.has(k)) draw.drop(k) }
		wanted.sort((a, b) => a[0] - b[0]); while (inWork.size < 2 && wanted.length) { const k = wanted.shift()[1]; inWork.add(k); baker.post({ px: Math.floor(k / 10), pz: k % 10 }) }
	}
	baker.on(m => { inWork.delete(m.px * 10 + m.pz); draw.add(m); around(me.x, me.z) })
	const closeBy = () => { for (let k = 0; k < 100; k++) if (reach(k, me.x, me.z) < 60 && !draw.pieces.has(k)) return false; return true }

	// what lies flat on the screen
	const black = $('#black'), blue = $('#blue'), dim = a => { black.style.opacity = a; black.style.display = a > .002 ? 'block' : 'none' }, playing = on => document.body.classList.toggle('play', on)
	let tape = 1, began = now(), fresh = clock(), held = null, limp = null, told = -1
	const legs = on => $('#run').classList.toggle('on', on)
	const face = yaw => { me.yaw = yaw; me.pitch = 0 }
	const long = v => { const s = Math.floor(v); return `${Math.floor(s / 3600)}:${String(Math.floor(s / 60) % 60).padStart(2, 0)}:${String(s % 60).padStart(2, 0)}` }
	let longest = 0; try { longest = +localStorage.getItem('longest') || 0 } catch (e) { }
	const ended = v => { longest = Math.max(longest, v); try { localStorage.setItem('longest', Math.floor(longest)) } catch (e) { } $('#lasted').textContent = `Tape ${tape}: ${long(v)}\n${Math.floor(v) >= Math.floor(longest) ? 'Your longest yet' : 'Your longest: ' + long(longest)}` }
	let fear = R.one(Pace.$calm()), wind = R.one(Pace.$fresh()), gait = R.one(Gait.$new()), pulse = 0, rush = 0; const shoes = R.one(Feet.$new(parts.HumanoidRootPart, 0))
	const wakeUp = () => { fear = R.one(Pace.$calm()); wind = R.one(Pace.$fresh()); gait = R.one(Gait.$new()); pulse = 0; Torch.$set(false); held = null; Him.$release(); if (limp) { limp.$drop(limp); limp = null } Eyes.$forget(); me.press = me.shift = false; legs(false); $('#lasted').textContent = ''; blue.style.display = 'none'; playing(true); $('#tape').textContent = 'Tape ' + tape; Ears.$quiet(false); began = now(); fresh = clock() }
	const reached = (at, since, sure) => { if (held) return; held = { at, from: cam.$CFrame, since, sure, off: false }; Body.$drop(); Torch.$set(false); Feet.$hush(); Him.$take(lua({ since, x: at.x, z: at.z, yaw: at.yaw })); Ears.$taken(); playing(false) }
	const put = (x, z, yaw) => { me.x = x; me.z = z; me.y = ground(x, z); me.vx = me.vz = me.down = 0; if (yaw !== undefined) face(yaw); around(x, z); jumped = true; tell() }
	let jumped = true, alive = false, packet = new Uint8Array(20)
	const tell = () => server.post({ t: 'me', x: me.x, y: me.y, z: me.z, vx: me.vx, vz: me.vz })
	const why = [], marks = []
	server.on(m => {
		if (m.t === 'where') { const b = new Uint8Array(20), d = new DataView(b.buffer); d.setFloat64(0, m.p[0], true); d.setFloat32(8, m.p[1], true); d.setFloat32(12, m.p[2], true); d.setFloat32(16, m.p[3], true); Him.$where(b) }
		else if (m.t === 'mode') {
			why.push([+(now() - began).toFixed(1), m.info.mode, m.why]); Him.$did(lua(m.info))
			if (m.info.mode === 'catch' && m.info.who === 1) { if (held) { held.sure = true; if (Math.abs(m.info.x - held.at.x) + Math.abs(m.info.z - held.at.z) > .05) Him.$take(lua({ since: held.since, x: m.info.x, z: m.info.z, yaw: m.info.yaw })); held.at = m.info } else reached(m.info, now() - Him.$LATE, true) }
		} else if (m.t === 'plan') { plans.set(m.key, m.plan); if (plans.size > 6) plans.delete(plans.keys().next().value); for (let i = waiting.length - 1; i >= 0; i--) if (waiting[i][0] === m.key) waiting.splice(i, 1)[0][1]() }
		else if (m.t === 'hello') { Him.$now = lua(m.info); m.places.forEach((n, i) => { const b = document.createElement('button'); b.textContent = n; b.onclick = () => { server.post({ t: 'go', i: i + 1 }); $('#menu').classList.remove('open') }; $('#places').append(b) }) }
		else if (m.t === 'woke') { tape = m.n; put(m.x, m.z, m.yaw); wakeUp(); alive = true }
		else if (m.t === 'print') marks.push(m.p)
		else if (m.t === 'go') { put(m.x, m.z, m.yaw); fresh = clock() + (m.why === 'fell' ? 1.3 : 0); if (m.why === 'fell') Ears.$fell() }
	})

	// thumbs, keys and mouse
	const keys = new Set(), stick = { id: null, x: 0, y: 0, dx: 0, dy: 0 }, look = { id: null, x: 0, y: 0 }, knob = $('#knob'), ring = $('#ring')
	const turn = (dx, dy, k) => { if (held) return; me.yaw -= dx * k; me.pitch = Math.min(1.4, Math.max(-1.4, me.pitch - dy * k)) }
	const field = $('#field')
	field.addEventListener('pointerdown', e => {
		if (e.pointerType === 'mouse') { if (document.pointerLockElement !== field && field.requestPointerLock) try { const p = field.requestPointerLock(); if (p && p.catch) p.catch(() => { }) } catch (x) { } look.id = e.pointerId; look.x = e.clientX; look.y = e.clientY; return }
		e.preventDefault(); try { field.setPointerCapture(e.pointerId) } catch (x) { }
		if (stick.id === null && e.clientX < innerWidth * .42) { stick.id = e.pointerId; stick.x = e.clientX; stick.y = e.clientY; stick.dx = stick.dy = 0; ring.style.cssText = `left:${e.clientX}px;top:${e.clientY}px;opacity:1` }
		else if (look.id === null) { look.id = e.pointerId; look.x = e.clientX; look.y = e.clientY }
	})
	addEventListener('pointermove', e => {
		if (e.pointerId === stick.id) { let x = e.clientX - stick.x, y = e.clientY - stick.y; const d = Math.hypot(x, y), m = 52; if (d > m) { x *= m / d; y *= m / d } stick.dx = d < 7 ? 0 : x / m; stick.dy = d < 7 ? 0 : y / m; knob.style.transform = `translate(${x}px,${y}px)` }
		else if (document.pointerLockElement === field) turn(e.movementX, e.movementY, .0026)
		else if (e.pointerId === look.id) { turn(e.clientX - look.x, e.clientY - look.y, e.pointerType === 'mouse' ? .004 : .0062); look.x = e.clientX; look.y = e.clientY }
	})
	const lift = e => { if (e.pointerId === stick.id) { stick.id = null; stick.dx = stick.dy = 0; ring.style.opacity = 0; knob.style.transform = '' } if (e.pointerId === look.id) look.id = null }
	addEventListener('pointerup', lift); addEventListener('pointercancel', lift)
	$('#run').addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); me.press = !(me.press || me.shift); me.shift = false; me.still = 0; legs(me.press) })
	$('#torch').addEventListener('pointerdown', e => { e.preventDefault(); e.stopPropagation(); Torch.$set(!Torch.$on) })
	addEventListener('keydown', e => { if (e.metaKey || e.ctrlKey) return; keys.add(e.code); if (e.code === 'ShiftLeft') { me.shift = true; me.low = false; legs(true) } if (e.code === 'KeyC' && !e.repeat) me.low = !me.low; if (e.code === 'KeyF' && !e.repeat) Torch.$set(!Torch.$on); if (/^(Arrow|Space)/.test(e.code)) e.preventDefault() })
	addEventListener('keyup', e => { keys.delete(e.code); if (e.code === 'ShiftLeft') { me.shift = false; legs(me.press) } })
	addEventListener('blur', () => { keys.clear(); me.shift = me.press = false; legs(false) })
	document.addEventListener('visibilitychange', () => { if (document.hidden) Sounds.ctx.suspend(); else Sounds.ctx.resume() })
	for (const ev of ['touchstart', 'touchmove', 'gesturestart', 'contextmenu']) document.addEventListener(ev, e => { if (!e.target.closest('button, #front, #menu')) e.preventDefault() }, { passive: false })
	$('#more').onclick = () => $('#menu').classList.toggle('open')
	let lamps = 1; for (const b of document.querySelectorAll('#light button')) b.onclick = () => { lamps = { Darker: .55, Normal: 1, Brighter: 1.7 }[b.textContent]; for (const o of document.querySelectorAll('#light button')) o.classList.toggle('on', o === b) }

	let q = Math.min(devicePixelRatio || 1, 1.6)
	const fit = () => draw.size(innerWidth, innerHeight, q); fit(); addEventListener('resize', fit)

	const move = dt => {
		let x = stick.dx + (keys.has('KeyD') || keys.has('ArrowRight') ? 1 : 0) - (keys.has('KeyA') || keys.has('ArrowLeft') ? 1 : 0), z = stick.dy + (keys.has('KeyS') || keys.has('ArrowDown') ? 1 : 0) - (keys.has('KeyW') || keys.has('ArrowUp') ? 1 : 0)
		const pad = navigator.getGamepads && [...navigator.getGamepads()].find(Boolean)
		if (pad) { const d = v => Math.abs(v) < .16 ? 0 : v; x += d(pad.axes[0] || 0); z += d(pad.axes[1] || 0); turn(d(pad.axes[2] || 0) * dt * 1000, d(pad.axes[3] || 0) * dt * 700, .003); if (pad.buttons[10] && pad.buttons[10].pressed && !me.press) { me.press = true; legs(true) } const b = !!(pad.buttons[3] && pad.buttons[3].pressed); if (b && !me.pad) Torch.$set(!Torch.$on); me.pad = b }
		if (me.bot) [x, z] = me.bot(dt)
		const m = Math.hypot(x, z); if (m > 1) { x /= m; z /= m }
		const going = m > .1; me.still = going ? 0 : me.still + dt; if (me.press && me.still > .35) { me.press = false; legs(me.shift) }
		rush = R.one(Pace.$fear(fear, now(), Him.$now.$mode === 'run' && Him.$now.$who === 1)); const quick = me.press || me.shift, can = R.one(Pace.$breathe(wind, dt, quick && last > 3, rush > 0)), want = (quick ? can ? Pace.$run + rush : Pace.$jog : me.low ? Pace.$crouch : Pace.$walk) * Ears.$drag(me.x, me.z); me.speed += (want - me.speed) * (1 - Math.exp(-dt * 7))
		const c = Math.cos(me.yaw), s = Math.sin(me.yaw), gx = (x * c + z * s) * me.speed, gz = (-x * s + z * c) * me.speed, k = 1 - Math.exp(-dt * 14)
		// over one of the holes there is nothing to stand on
		const hole = Finds.$pits.$pits.slice(1).find(b => me.x > b[1] + .3 && me.x < b[3] - .3 && me.z > b[2] + .3 && me.z < b[4] - .3)
		if (hole || me.hole && me.y < -.5 && !Pools.$wet(me.x, me.z)) {
			const b = hole || me.hole; me.hole = b; me.down = (me.down || 0) + 80 * dt; me.y = Math.max(-40, me.y - me.down * dt)
			me.x = Math.min(b[3] - 1, Math.max(b[1] + 1, me.x + me.vx * dt)); me.z = Math.min(b[4] - 1, Math.max(b[2] + 1, me.z + me.vz * dt)); return 0
		}
		me.down = 0
		me.vx += (gx - me.vx) * k; me.vz += (gz - me.vz) * k
		const ox = me.x, oz = me.z, [nx, nz] = push(me.x + me.vx * dt, me.z + me.vz * dt), y = ground(nx, nz)
		if (y < me.y + 2.2) { me.x = nx; me.z = nz }
		me.y += (ground(me.x, me.z) - me.y) * (1 - Math.exp(-dt * 13))
		return dt > 0 ? Math.hypot(me.x - ox, me.z - oz) / dt : 0
	}
	const near = () => { let d = Infinity; for (const w of Pools.$ways.slice(1)) d = Math.min(d, Math.hypot(w[1] - me.x, w[2] - me.z)); return Math.max(0, 1 - d / 70) }
	// the light of the pool room you are in, and the daylight near you (Mood, Glow.kinds)
	const Pool_ = load('shared/Pools'), KINDS = load('shared/Glow').$kinds, flatten = k => { const q = KINDS['$' + k]; return { ambient: q.$ambient.slice(1), fog: q.$fog.slice(1), tint: q.$tint.slice(1), gone: q.$gone, mirror: q.$mirror, ripple: q.$ripple } }
	const suns = Pool_.$plans.slice(1).flatMap(p => p.$lamps.slice(1)).filter(l => l.$pool === 'sun'); let light = flatten('dim'), kind = 'dim'
	const lights = (e, now, dt) => {
		kind = Pool_.$light(e.$X, e.$Z) || kind; const to = flatten(kind), k = now || wet < .05 ? 1 : 1 - Math.exp(-dt * 2.4), m = (a, b) => a + (b - a) * k
		light = { ambient: light.ambient.map((v, i) => m(v, to.ambient[i])), fog: light.fog.map((v, i) => m(v, to.fog[i])), tint: light.tint.map((v, i) => m(v, to.tint[i])), gone: m(light.gone, to.gone), mirror: m(light.mirror, to.mirror), ripple: m(light.ripple, to.ripple) }
		const d = l => (l[1] - e.$X) ** 2 + (l[2] - e.$Z) ** 2; suns.sort((a, b) => d(a) - d(b)); draw.U.suns.value.forEach((v, i) => v.set(suns[i][1], suns[i].$y, suns[i][2], suns[i].$size / 2))
	}
	const lin = v => v <= .04045 ? v / 12.92 : ((v + .055) / 1.055) ** 2.4, mixc = (a, b, t, k = 1) => a.map((v, i) => (lin(v) + (lin(b[i]) - lin(v)) * t) * k)
	let sunk = 0, wet = 0, wide = 0, odd = 0, own = null, at = clock(), said = 0, last = 0, looked = 0, busy = 0, beats = 0, low = 0, frames = 0
	const frame = () => {
		requestAnimationFrame(frame)
		const t = clock(), dt = Math.min(.1, t - at), serverNow = now(); at = t; if (!alive || dt <= 0 || debug.still) return
		let speed = 0
		if (!held) { speed = move(dt); stand() }
		sunk += ((me.low ? 1.72 : 0) - sunk) * (1 - Math.exp(-dt * 8)); me.out = R.one(Lean.$step(dt, me.x, me.z, me.yaw, last < Pace.$loud))
		Feet.$tick(dt)
		last += (speed - last) * (1 - Math.exp(-dt * 18))
		if (t - said > .05) { said = t; tell() }
		if (t - looked > .4) { looked = t; around(me.x, me.z) }
		if (!held) cam.$CFrame = CFrame.$new(me.x, me.y + 4.55 - sunk, me.z).mul(CFrame.$Angles(0, me.yaw, 0)).mul(CFrame.$Angles(me.pitch, 0, 0))
		const plainView = cam.$CFrame
		let target; const n0 = Him.$now; if (n0.$who === 1) target = cam.$CFrame.$Position
		Him.$step(serverNow, dt, target)
		const n = Him.$now, p = Him.$root.$Position, age = Him.$time - n.$since, h = held
		if (h) {
			const u = Him.$time - h.since
			if (!h.sure && u > 1.2) { wakeUp(); return }
			const plan = Him.$plan, stomp = plan && plan.$stomp
			if (u < Kill.$SLAM || !stomp) { Eyes.$held(cam, Him.$mine, h.from, Math.min(u, Kill.$SLAM - .01), serverNow % 1000, Him.$head); dim(0) }
			else if (u < stomp) {
				if (!limp) limp = Limp.$new(person)
				Eyes.$lying(cam, plan, u, Him.$playing, Him.$age, Him.$from, R.sub(cam.$CFrame.$Position, p).$Magnitude)
				const hit = u - Kill.$SLAM; blue.style.display = hit > .05 && hit < .09 ? 'flex' : 'none'; dim(hit < .05 ? 1 : Math.min(1, Math.max(0, (u - stomp + .05) / .05)))
			} else if (!h.off) { h.off = true; Ears.$crushed(); Ears.$quiet(true); dim(1); ended(h.since - began); blue.style.display = 'flex' }
			if (limp && plan && stomp) limp.$step(limp, plan, u, dt, Him.$hand, Eyes.$lens(plan, u))
			if (!h.off) Ears.$step(dt, cam.$CFrame.$Position, p.$X, p.$Z, Him.$playing, Him.$age, Him.$from, u < Kill.$SLAM + .7)
		} else {
			const eye = cam.$CFrame.$Position
			Ears.$ending(n.$mode === 'catch' || n.$mode === 'halt' && n.$after !== undefined)
			Ears.$step(dt, eye, p.$X, p.$Z, Him.$playing, Him.$age, Him.$from)
			if (n.$mode === 'run' && age > .2 && Math.hypot(me.x - p.$X, me.z - p.$Z) < 3.4 && !Place.$wet(me.x, me.z) && Place.$clear(me.x, me.z, p.$X, p.$Z)) {
				const yaw = Him.$root.$ToOrientation(Him.$root).v[1], [x, z, y] = all(Place.$face(me.x, me.z, p.$X, p.$Z, yaw))
				tell(); server.post({ t: 'touch', x, z, yaw: y }); reached({ x, z, yaw: y }, Him.$time, false); return
			}
			gait.$tired = wind.$tired; gait.$light = Torch.$held; gait.$pitch = me.pitch; gait.$low = sunk / 1.72; gait.$lean = Lean.$now
			{ const s = Math.sin(me.yaw), c = Math.cos(me.yaw), k = Math.min(1, last / Math.max(.01, Math.hypot(me.vx, me.vz))), foot = R.one(Gait.$step(gait, dt, (-me.vx * s - me.vz * c) * k, (me.vx * c - me.vz * s) * k, me.yaw)); if (foot) Feet.$down(shoes, foot, last > Pace.$loud * Ears.$drag(me.x, me.z), me.x, me.z) }
			Feet.$step(shoes)
			const hard = Math.max(n.$mode === 'run' && n.$who === 1 ? 1 : 0, wind.$tired * .85); pulse += (hard - pulse) * (1 - Math.exp(-dt * (hard > pulse ? 1.4 : .16))); Feet.$heart(pulse)
			{ const w = $('#wind'); w.style.opacity = wind.$left < .995 ? 1 : 0; w.firstChild.style.width = wind.$left * 100 + '%'; w.classList.toggle('dry', wind.$dry) }
			const k = gait.$run + .4 * gait.$walk, ph = 2 * Math.PI * gait.$phase, arm = R.one(Body.$step(t, dt, cam, person, gait, Torch.$arm(cam.$CFrame, v3(Math.cos(ph) * .05 * k, Math.cos(2 * ph) * .06 * k, 0)), Torch.$held, sunk))
			Torch.$step(t, dt, cam.$CFrame, arm, wind.$tired, person, !!me.low, Lean.$now)
			Eyes.$after(cam, dt, serverNow % 1000, last, gait, Him.$playing, Him.$age, p.$X, p.$Z, Him.$from, me.out)
			dim(Math.max(Math.min(1, Math.max(0, -me.y / 9)) * (Finds.$at(me.x, me.z) ? 1 : 0), 1 - Math.min(1, Math.max(0, (t - fresh - .15) / .7)) * (closeBy() ? 1 : 0))); if (!closeBy()) fresh = Math.max(fresh, t - .15)
			const s = Math.floor(serverNow - began); if (s !== told) { told = s; $('#clock').textContent = long(s); $('#dot').style.opacity = s % 2 ? .25 : 1 }
		}
		const jumping = jumped, e = cam.$CFrame.$Position, inside = Pools.$wet(e.$X, e.$Z); wet = jumped ? +inside : Math.min(1, Math.max(0, wet + (inside ? dt : -dt) / 1.3)); const out = Street.$inside(e.$X, e.$Z); wide = jumped ? +out : Math.min(1, Math.max(0, wide + (out ? dt : -dt) / 1.6)); const found = Finds.$at(e.$X, e.$Z), mood = found && found.$mood; if (mood) own = mood; odd = jumped ? +!!mood : Math.min(1, Math.max(0, odd + (mood ? dt : -dt) / 1.6)); jumped = false
		const w = wet * wet * (3 - 2 * wet), U = draw.U; Ears.$away(Math.max(wet, own ? own.$hush * odd : 0), 1); if (!(h && h.off)) Sounds.pools(w, inside ? 1 : near() ** 1.6 * .8)
		lights(e, jumping, dt)
		const o = wide * wide * (3 - 2 * wide), f = odd * odd * (3 - 2 * odd), mix = (a, b, k) => a.map((v, i) => v + (b[i] - v) * k), to = (a, b, c) => { const v = mix(a, b, o); return own ? mix(v, c.slice(1), f) : v } // the light of the street and of the places to find (Mood)
		U.amb.value.setRGB(...mixc(to([.63, .6, .51], [.58, .53, .385], own && own.$ambient), light.ambient, w, 1.22)); U.fog.value.setRGB(...mixc(to([.37, .335, .235], [.17, .145, .07], own && own.$fog), light.fog, w)); { let g = 330 + 130 * o; if (own) g += (own.$gone - g) * f; U.gone.value = g + (light.gone - g) * w; U.rip.value.set(...light.tint.map(v => v * (1 - light.ripple) * w)); U.mir.value = light.mirror / .22 } U.over.value = 2 ** (.1 - .1 * w); U.time.value = t % 10000; U.lamps.value = lamps
		while (marks.length && (marks.length > 120 || Wet.$shows(lua(marks[0]), serverNow) <= 0)) marks.shift()
		draw.prints(marks, p => Wet.$shows(lua(p), serverNow))
		poseHim(); draw.him(Math.hypot(p.$X - e.$X, p.$Z - e.$Z) < 340, p.$X, p.$Z)
		draw.frame(cam.$CFrame, cam.$FieldOfView)
		if (debug.after) debug.after()
		cam.$CFrame = held ? cam.$CFrame : plainView
		// too much for this screen?  Then a little less sharp
		busy += dt; beats++; frames++; if (busy > 2.5) { const f = beats / busy; if (f < 48 && q > .7 && t > 8) { q = Math.max(.7, q * .85); fit() } else if (f > 58 && q < Math.min(devicePixelRatio || 1, 1.6) && ++low > 6) { low = 0; q *= 1.06; fit() } debug.fps = f; busy = beats = 0 }
	}
	const debug = window.game = { kit: { Inst, v3, CFrame, workspace }, Torch, Lean, Body, get gait() { return gait }, me, Him, cam, draw, server, why, get held() { return held }, get fps() { return this.f }, set fps(v) { this.f = v }, get frames() { return frames }, put, load, get q() { return q }, limp: () => limp, dim, poseHim, Beat: load('shared/Beat') }

	say.textContent = 'Tap to wake up'; document.body.classList.add('ready')
	const go = () => {
		if (document.body.classList.contains('go')) return; document.body.classList.add('go')
		try { if (navigator.audioSession) navigator.audioSession.type = 'playback' } catch (e) { }
		Sounds.ctx.resume(); Ears.$start(); dim(1); server.post({ t: 'hello' }); frame()
	}
	$('#front').addEventListener('click', go); addEventListener('keydown', e => { if (e.code === 'Enter' || e.code === 'Space') go() })
}
start().catch(e => { console.error(e); $('#say').textContent = 'It broke: ' + e.message })
