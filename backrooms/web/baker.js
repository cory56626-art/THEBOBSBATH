// Runs in the background: turns a piece of the building (Rooms, Pools) into triangles and works out how much lamp light falls on every corner of them,
// with the shadows the walls throw.  Strengths and ranges are the game's own (Glow).
'use strict'
const Baker = shapes => {
	const Rooms = load('shared/Rooms'), Pools = load('shared/Pools'), Glow = load('shared/Glow'), Street = load('shared/Street'), Finds = load('shared/Finds'), TOP = Street.$top
	const S = Rooms.$piece, P = Rooms.$pieces, H = Rooms.$height, B = 12, W = S * P / B
	const bins = new Array(W * W), low = new Array(W * W), known = new Set(), lampsAt = new Map(), list = t => t.slice(1)
	// everything that throws a shadow, by squares of 12
	const learn = (px, pz) => {
		const k = px * P + pz; if (px < 0 || pz < 0 || px >= P || pz >= P || known.has(k)) return; known.add(k)
		const q = Rooms.$at(px, pz)
		for (const b of [...list(q.$walls), ...list(q.$pillars)].filter(b => !b.$low && !(b.$door && b.$state !== 0))) for (let i = Math.max(0, Math.floor(b[1] / B)); i <= Math.min(W - 1, Math.floor(b[3] / B)); i++) for (let j = Math.max(0, Math.floor(b[2] / B)); j <= Math.min(W - 1, Math.floor(b[4] / B)); j++) (bins[i * W + j] || (bins[i * W + j] = [])).push(b[1], b[2], b[3], b[4])
		for (const b of [...(q.$low ? list(q.$low) : []), ...list(q.$walls).filter(b => b.$low)]) for (let i = Math.floor(b[1] / B); i <= Math.floor(b[3] / B); i++) for (let j = Math.floor(b[2] / B); j <= Math.floor(b[4] / B); j++) (low[i * W + j] || (low[i * W + j] = [])).push(b[1], b[2], b[3], b[4], b.$y1)
		lampsAt.set(k, list(q.$lamps).filter(l => l[3] > 0 && l.$pool !== 'sun').map(l => { const g = Glow(l); return { x: l[1], z: l[2], y: g.$y, f: l[3] === 2, power: g.$power, range: g.$range, c: [g.$color[1], g.$color[2], g.$color[3]].map(v => v ** 2.2), deep: g.$deep, round: g.$round, cone: g.$cone && [g.$cone[1], g.$cone[2]], wide: l.$post ? .7 : l.$lantern || l.$glow && !l.$w ? .2 : l.$w || l.$size || 3.4 } }))
	}
	const clear = (x0, z0, x1, z1) => {
		const dx = x1 - x0, dz = z1 - z0, n = Math.max(1, Math.ceil(Math.max(Math.abs(dx), Math.abs(dz)) / 6)); let last = -1
		for (let s = 0; s <= n; s++) {
			const i = Math.floor((x0 + dx * s / n) / B), j = Math.floor((z0 + dz * s / n) / B), k = i * W + j
			if (k === last || i < 0 || j < 0 || i >= W || j >= W) continue; last = k
			const b = bins[k]; if (!b) continue
			for (let q = 0; q < b.length; q += 4) {
				let lo = 0, hi = 1
				if (Math.abs(dx) < 1e-9) { if (x0 <= b[q] || x0 >= b[q + 2]) continue } else { let a = (b[q] - x0) / dx, c = (b[q + 2] - x0) / dx; if (a > c) { const t = a; a = c; c = t } if (a > lo) lo = a; if (c < hi) hi = c; if (lo >= hi) continue }
				if (Math.abs(dz) < 1e-9) { if (z0 <= b[q + 1] || z0 >= b[q + 3]) continue } else { let a = (b[q + 1] - z0) / dz, c = (b[q + 3] - z0) / dz; if (a > c) { const t = a; a = c; c = t } if (a > lo) lo = a; if (c < hi) hi = c; if (lo >= hi) continue }
				return false
			}
		}
		return true
	}
	// and the low things, which the light goes over: is one of them in the way from the floor at x0, z0 to a lamp y1 up?
	const over = (x0, z0, x1, y1, z1) => {
		const dx = x1 - x0, dz = z1 - z0, n = Math.max(1, Math.ceil(Math.max(Math.abs(dx), Math.abs(dz)) / 6)); let last = -1
		for (let s = 0; s <= n; s++) {
			const i = Math.floor((x0 + dx * s / n) / B), j = Math.floor((z0 + dz * s / n) / B), k = i * W + j; if (k === last || i < 0 || j < 0 || i >= W || j >= W) continue; last = k
			const b = low[k]; if (!b) continue
			for (let q = 0; q < b.length; q += 5) {
				let lo = 0, hi = 1
				if (Math.abs(dx) < 1e-9) { if (x0 <= b[q] || x0 >= b[q + 2]) continue } else { let a = (b[q] - x0) / dx, c = (b[q + 2] - x0) / dx; if (a > c) { const t = a; a = c; c = t } if (a > lo) lo = a; if (c < hi) hi = c; if (lo >= hi) continue }
				if (Math.abs(dz) < 1e-9) { if (z0 <= b[q + 1] || z0 >= b[q + 3]) continue } else { let a = (b[q + 1] - z0) / dz, c = (b[q + 3] - z0) / dz; if (a > c) { const t = a; a = c; c = t } if (a > lo) lo = a; if (c < hi) hi = c; if (lo >= hi) continue }
				if (lo * y1 < b[q + 4]) return false
			}
		}
		return true
	}
	class Sheet {
		constructor() { this.p = []; this.n = []; this.t = []; this.l = []; this.d = []; this.i = [] }
		at(x, y, z, nx, ny, nz, u, v, lit) { this.p.push(x, y, z); this.n.push(Math.round(nx * 127), Math.round(ny * 127), Math.round(nz * 127), 0); this.t.push(u, v); this.l.push(lit[0], lit[1], lit[2], lit[3]); this.d.push(lit[4], lit[5], lit[6], 0); return this.p.length / 3 - 1 }
	}
	const enc = e => Math.min(255, Math.round(Math.sqrt(Math.max(0, e) / 4) * 255))
	return (px, pz) => {
		for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) learn(px + i, pz + j)
		const x0 = px * S, z0 = pz * S, wet = !!Pools.$of(px, pz), piece = Rooms.$at(px, pz), sheets = {}
		const sheet = k => sheets[k] || (sheets[k] = new Sheet())
		const near = []
		for (let i = -1; i <= 1; i++) for (let j = -1; j <= 1; j++) if (px + i >= 0 && pz + j >= 0 && px + i < P && pz + j < P) for (const l of lampsAt.get((px + i) * P + pz + j)) if (l.x > x0 - 60 && l.x < x0 + S + 60 && l.z > z0 - 60 && l.z < z0 + S + 60) near.push(l)
		// by squares of 24, so a corner asks only a few of them
		const Q = 24, by = new Map()
		const some = (x, z) => {
			const k = Math.floor(x / Q) * 1000 + Math.floor(z / Q); let l = by.get(k)
			if (!l) { const a = (Math.floor(x / Q) + .5) * Q, c = (Math.floor(z / Q) + .5) * Q; by.set(k, l = near.filter(l => Math.abs(l.x - a) < l.range + Q / 2 && Math.abs(l.z - c) < l.range + Q / 2)) }
			return l
		}
		let floor = false // the floor asks for the shadows of the low things as well
		const lit = (x, y, z, nx, ny, nz) => {
			const sx = x + nx * .25, sz = z + nz * .25; let r = 0, g = 0, b = 0, fl = 0, dx = 0, dy = 0, dz = 0
			for (const l of some(x, z)) {
				let lx = l.x - x, ly = l.y - y, lz = l.z - z; const d = Math.sqrt(lx * lx + ly * ly + lz * lz); if (d >= l.range || d < .01) continue
				lx /= d; ly /= d; lz /= d
				const ndl = nx * lx + ny * ly + nz * lz; if (ndl <= 0) continue
				let cone = l.deep || l.round ? 1 : Math.min(1, Math.max(0, l.cone ? (ly - l.cone[0]) / (l.cone[1] - l.cone[0]) : (ly - .17) / .25)); if (cone <= 0) continue
				if (l.cone) cone = cone * cone * (3 - 2 * cone)
				if (floor && y < .3 && !over(sx, sz, l.x, l.y, l.z)) continue
				const f = 1 - (d / l.range) ** 4; let e = .8 * l.power * f * f * cone * ndl * Math.PI * .55; if (e < .004) continue
				if (!l.deep) { // soft: two ends of the lamp
					const q = l.wide * .3, along = Math.abs(lx) > Math.abs(lz); let v = 0
					if (clear(sx, sz, l.x + (along ? 0 : q), l.z + (along ? q : 0))) v += .5
					if (clear(sx, sz, l.x - (along ? 0 : q), l.z - (along ? q : 0))) v += .5
					if (!v) continue; e *= v
				}
				if (l.f) fl += e; else { r += e * l.c[0]; g += e * l.c[1]; b += e * l.c[2] }
				dx += lx * e; dy += ly * e; dz += lz * e
			}
			const m = Math.hypot(dx, dy, dz) || 1
			return [enc(r), enc(g), enc(b), enc(fl), Math.round(dx / m * 127), Math.round(dy / m * 127), Math.round(dz / m * 127)]
		}
		const cuts = (a, b, step) => { const n = Math.max(1, Math.round((b - a) / step)), o = []; for (let i = 0; i <= n; i++) o.push(a + (b - a) * i / n); return o }
		// one flat side: us along it, vs down it
		const side = (s, us, vs, at, n, uv, how) => {
			const first = []
			for (const u of us) for (const v of vs) { const p = at(u, v), t = uv(u, v), q = how ? how(p) : p; first.push(s.at(p[0] - x0, p[1], p[2] - z0, n[0], n[1], n[2], t[0], t[1], lit(q[0], q[1], q[2], n[0], n[1], n[2]))) }
			const w = vs.length, A = at(us[0], vs[0]), U = at(us[1], vs[0]), V = at(us[0], vs[1])
			const e = [U[0] - A[0], U[1] - A[1], U[2] - A[2]], f = [V[0] - A[0], V[1] - A[1], V[2] - A[2]]
			const out = (e[1] * f[2] - e[2] * f[1]) * n[0] + (e[2] * f[0] - e[0] * f[2]) * n[1] + (e[0] * f[1] - e[1] * f[0]) * n[2] > 0
			for (let i = 0; i < us.length - 1; i++) for (let j = 0; j < w - 1; j++) { const a = first[i * w + j], b = first[(i + 1) * w + j], c = first[i * w + j + 1], d = first[(i + 1) * w + j + 1]; if (out) s.i.push(a, b, c, b, d, c); else s.i.push(a, c, b, b, c, d) }
		}
		const FACES = [[1, -1, 0], [2, 1, 0], [4, 0, -1], [8, 0, 1]]
		// the four upright sides of a box
		const round = (name, b, y0, y1, mask, wide, top, step, rows, how) => {
			for (const [bit, nx, nz] of FACES) {
				if (!(mask & bit)) continue
				const lo = nx ? b[2] : b[1], hi = nx ? b[4] : b[3]; if (hi - lo < .02) continue
				const at = nx ? (nx < 0 ? b[1] : b[3]) : nz < 0 ? b[2] : b[4], s = nx ? -nx : nz
				side(sheet(name), cuts(lo, hi, step), rows || cuts(y0, y1, step), nx ? (u, v) => [at, v, u] : (u, v) => [u, v, at], [nx, 0, nz], (u, v) => [s * u / wide, (top - v) / wide], how)
			}
		}
		const flat = (name, b, y, ny, wide, step) => side(sheet(name), cuts(b[1], b[3], step), cuts(b[2], b[4], step), (u, v) => [u, y, v], [0, ny, 0], (u, v) => [u / wide, v * ny / wide])
		const shade = (b, y) => { // the dark a wall throws round its foot
			const s = sheet('shade'), r = 1.5, X = [b[1] - r, b[1], b[3], b[3] + r], Z = [b[2] - r, b[2], b[4], b[4] + r], T = [0, .5, .5, 1], id = [], no = [0, 0, 0, 0, 0, 0, 0]
			for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) id.push(s.at(X[i] - x0, y, Z[j] - z0, 0, 1, 0, T[i], T[j], no))
			for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) if (i !== 1 || j !== 1) { const a = i * 4 + j; s.i.push(id[a], id[a + 1], id[a + 4], id[a + 4], id[a + 1], id[a + 5]) }
		}
		const boxes = [...list(piece.$walls), ...list(piece.$pillars)]
		// a picture with a colour on it (sheets that begin with p_).  It gets dark going down a hole
		const colour = (s, c) => { s.c = s.c || []; for (let i = s.c.length / 3; i < s.p.length / 3; i++) { const y = s.p[i * 3 + 1], k = y < -.05 ? .7 * Math.exp(y / 3.6) : 1; s.c.push(c[0] * k, c[1] * k, c[2] * k) } }
		const tinted = (name, b, y0, y1, mask, u, top, c) => { round(name, b, y0, y1, mask, u, top, y1 - y0 > 12 ? 4 : 3); colour(sheet(name), c) }
		const panel = b => {
			const n = 'p_' + b.$pic, c = b.$tint ? list(b.$tint) : [255, 255, 255], u = b.$u || 3
			tinted(n, b, b.$y0, b.$y1, b.$mask, u, b.$y1, c); flat(n, b, b.$y1, 1, u, 3); if (b.$y0 > 0) flat(n, b, b.$y0, -1, u, 3); colour(sheet(n), c)
		}
		const doors = []
		for (const b of boxes) {
			if (b.$kind === 'tile') { round('tile', b, Math.max(b.$y0, -3), b.$y1, b.$mask, 3, b.$y1, 4); continue }
			if (b.$kind === 'tall') { round('tall', b, 0, TOP, b.$mask, 3, TOP, 6, [0, 1.6, 4.2, 8, 13, 20, 30, TOP]); const t = [0, b[1] - .036, b[2] - .036, b[3] + .036, b[4] + .036]; round('trim', t, 0, .33, b.$mask, 3, H, 6, [0, .33]); flat('trim', t, .33, 1, 3, 6); shade(b, .02); continue }
			if (b.$kind === 'column') {
				const s = sheet('tile'), cx = (b[1] + b[3]) / 2, cz = (b[2] + b[4]) / 2, r = 1.35, ys = cuts(-3, b.$y1, 3.2), n = 20, id = []
				for (let i = 0; i <= n; i++) { const a = i / n * 2 * Math.PI, c = Math.cos(a), d = Math.sin(a); for (const y of ys) id.push(s.at(cx + c * r - x0, y, cz + d * r - z0, c, 0, d, -i / n * 3, (b.$y1 - y) / 3, lit(cx + c * (r + .15), y, cz + d * (r + .15), c, 0, d))) }
				for (let i = 0; i < n; i++) for (let j = 0; j < ys.length - 1; j++) { const a = i * ys.length + j; s.i.push(id[a], id[a + 1], id[a + ys.length], id[a + ys.length], id[a + 1], id[a + ys.length + 1]) }
				continue
			}
			if (b.$kind === 'guard') continue
			if (b.$crawl) { const flatly = b[3] - b[1] > b[4] - b[2]; round('wall', b, Rooms.$hole, H, flatly ? 12 : 3, 3, H, 3, [Rooms.$hole, 6.9, 8.4, H]); tinted('p_wall', b, Rooms.$hole, Rooms.$hole + .001, 0, 3, H, [200, 180, 110]); flat('trim', b, Rooms.$hole, -1, 3, 3); continue }
			if (b.$half) { const y = b.$y1, c = [0, b[1] - .07, b[2] - .07, b[3] + .07, b[4] + .07], t = [0, b[1] - .036, b[2] - .036, b[3] + .036, b[4] + .036]; round('wall', b, 0, y, 15, 3, y, 3, [0, 1.6, y]); round('trim', c, y - .04, y + .12, 15, 3, H, 6, [y - .04, y + .12]); flat('trim', c, y + .12, 1, 3, 3); round('trim', t, 0, .33, 15, 3, H, 6, [0, .33]); flat('trim', t, .33, 1, 3, 6); shade(b, .02); continue }
			if (b.$door) { doors.push(b); round('wall', b, 8.48, H, b.$flat ? 12 : 3, 3, H, 3, [8.48, H]); flat('trim', b, 8.48, -1, 3, 3); continue }
			if (b.$kind === 'panel') { panel(b); if (b.$y0 === 0) shade(b, .02); continue }
			if (b.$tint) { tinted('p_wall', b, 0, H, 15, 3, H, list(b.$tint)); const t = [0, b[1] - .036, b[2] - .036, b[3] + .036, b[4] + .036]; round('trim', t, 0, .33, 15, 3, H, 6, [0, .33]); flat('trim', t, .33, 1, 3, 6); shade(b, .02); continue }
			round('wall', b, 0, H, 15, 3, H, 3, [0, 1.6, 4.2, 6.9, 8.4, H])
			const t = [0, b[1] - .036, b[2] - .036, b[3] + .036, b[4] + .036]
			round('trim', t, 0, .33, 15, 3, H, 6, [0, .33]); flat('trim', t, .33, 1, 3, 6); shade(b, .02)
		}
		const L = []
		for (const l of list(piece.$lamps)) {
			const lamp = l.$y !== undefined, w = (lamp ? l.$size : 3.6) / 2, d = (lamp ? l.$size : 1.8) / 2, y = lamp ? l.$y - (l.$deep ? 0 : .06) : H - .03
			if (l.$lantern || l.$glow && !l.$w || l.$pool === 'sky' || l.$pool === 'well') continue
			if (l.$glow) { L.push([l[1] - x0, y, l[2] - z0, l.$w / 2, l.$d / 2, 5]); continue }
			if (l.$post) { L.push([l[1] - x0, l.$y - .06, l[2] - z0, 1.1, .37, 5]); continue }
			if (l.$pool) { const bed = l.$pool === 'glow' || l.$pool === 'amber'; L.push([l[1] - x0, bed ? l.$y + .06 : y, l[2] - z0, w, d, bed ? (l.$pool === 'amber' ? 7 : 4) : l.$pool === 'sun' ? 8 : l[3] ? 3 : 6]); continue }
			L.push([l[1] - x0, y, l[2] - z0, w, d, lamp ? (l.$deep ? 4 : 3) : l[3]])
		}
		// the street and the house: things made elsewhere (tools/street_shapes.py), and boxes in the colours of the house
		const paint = (k, r, g, b) => { const s = sheet(k); s.c = s.c || []; while (s.c.length < s.p.length) s.c.push(r, g, b) }
		const dab = (b, y0, y1, c) => { round('paint', b, y0, y1, 15, 3, y1, 12); flat('paint', b, y1, 1, 3, 12); flat('paint', b, y0, -1, 3, 12); paint('paint', ...c) }
		// the doors, the way client Hinges hangs them
		for (const b of doors) {
			const X = (b[1] + b[3]) / 2, Z = (b[2] + b[4]) / 2, plane = b.$flat ? 0 : Math.PI / 2, base = plane + (b.$hinge < 0 ? Math.PI : 0), turn = (x, z, a) => [x * Math.cos(a) + z * Math.sin(a), -x * Math.sin(a) + z * Math.cos(a)]
			const tip = -(b.$flat ? Math.cos(base) : Math.sin(base)), swing = b.$state * (b.$wide || 104) * Math.PI / 180 * (tip > 0 ? 1 : -1)
			for (const k of ['Frame', 'Leaf', 'Brass']) {
				const m = shapes['Door' + k], s = sheet(m.pic ? 'p_' + m.pic : 'paint'), from = s.p.length / 3, c = b.$tint && k === 'Leaf' ? m.color.map((v, i) => b.$tint[i + 1]) : m.color
				for (let i = 0; i < m.p.length; i += 3) {
					let p = [m.p[i] + m.mid[0], m.p[i + 2] + m.mid[2]], n = [m.n[i], m.n[i + 2]]
					if (k === 'Frame') p = turn(...p, plane), n = turn(...n, plane)
					else { p = turn(p[0] + 1.86, p[1], swing); p = turn(p[0] - 1.86, p[1], base); n = turn(...n, swing + base) }
					const y = m.p[i + 1] + m.mid[1]; s.at(p[0] + X - x0, y, p[1] + Z - z0, n[0], m.n[i + 1], n[1], m.t[i / 3 * 2], m.t[i / 3 * 2 + 1], lit(p[0] + X + n[0] * .3, y, p[1] + Z + n[1] * .3, n[0], m.n[i + 1], n[1]))
				}
				for (const i of m.i) s.i.push(from + i)
				m.pic ? colour(s, c) : paint('paint', ...c)
			}
		}
		const find = Finds.$of(px, pz), put = find ? list(find.$solids) : piece.$solids ? list(piece.$solids) : []
		for (const b of [...list(Street.$solids(px, pz)), ...put]) {
			const k = b.$kind
			if (k === 'head') { round('tall', b, b.$y0, b.$y1, b.$mask, 3, b.$y1, 6, [b.$y0, 13, 20, 30, TOP]); flat('trim', b, b.$y0, -1, 3, 6) }
			else if (k === 'boards') round('boards', b, b.$y0, b.$y1, b.$mask, 4.4, b.$y1, 3)
			else if (k === 'wood' || k === 'rail') dab(b, b.$y0, b.$y1, list(b.$color))
			else if (k === 'slab') { flat('concrete', b, b.$y1, 1, 12, 3); round('concrete', b, b.$y0, b.$y1, 15, 12, b.$y1, 6) }
			else if (k === 'wire') round('wire', b, b.$y0, b.$y1, b.$mask & 5, .5, b.$y1, 3)
			else if (k === 'window') side(sheet('window'), cuts(b[1], b[3], 3), [b.$y0, b.$y1], (u, v) => [u, v, b[2]], [0, 0, -1], (u, v) => [(b[3] - u) / (b[3] - b[1]), (b.$y1 - v) / (b.$y1 - b.$y0)])
			else if (k === 'panel') panel(b)
			else if (k === 'dark') dab(b, b.$y0, b.$y1, [5, 5, 4])
			else if (k === 'roof') { flat(b.$pale ? 'dim' : 'roof', b, b.$y0, -1, 14.4, 12) }
			else if (k === 'shine') { round('green', b, b.$y0, b.$y1, 8, 3, b.$y1, 3) }
			else if (k === 'flap') { const n = 'p_carpet', s = sheet(n); flat(n, b, b.$y1, 1, 4, 2); colour(s, [226, 224, 220]) }
			else if (k === 'soft') { round('p_cloth', b, b.$y0, b.$y1, 15, 3, b.$y1, 3); colour(sheet('p_cloth'), list(b.$tint)); flat('p_cloth', b, b.$y1, 1, 3, 3); colour(sheet('p_cloth'), list(b.$tint)) }
			else if (k === 'thing') {
				const big = b.$scale || 1
				const m = shapes[b.$shape], own = m.pic !== undefined && (m.pic ? 'p_' + m.pic : 'paint'), s = sheet(own || (b.$flat ? 'turf' : b.$glow ? 'glow' : b.$shape === 'Fridge' ? 'enamel' : 'paint')), from = s.p.length / 3, c = Math.cos, q = Math.sin
				const turn = (x, y, z) => { let X = x * c(b.$roll) - y * q(b.$roll), Y = x * q(b.$roll) + y * c(b.$roll), Z = z; let Y2 = Y * c(b.$tip) - Z * q(b.$tip), Z2 = Y * q(b.$tip) + Z * c(b.$tip); return [X * c(b.$yaw) + Z2 * q(b.$yaw), Y2, -X * q(b.$yaw) + Z2 * c(b.$yaw)] }
				for (let i = 0; i < m.p.length; i += 3) { const p = turn(m.p[i] * big, m.p[i + 1] * big, m.p[i + 2] * big), n = turn(m.n[i], m.n[i + 1], m.n[i + 2]), X = p[0] + b.$x, Y = p[1] + b.$y, Z = p[2] + b.$z; floor = !!b.$flat; s.at(X - x0, Y, Z - z0, n[0], n[1], n[2], m.t[i / 3 * 2], m.t[i / 3 * 2 + 1], lit(X, Y, Z, n[0], n[1], n[2])); floor = false }
				for (const i of m.i) s.i.push(from + i)
				if (own) colour(s, m.color)
				else if (!b.$flat && !b.$glow) paint(b.$shape === 'Fridge' ? 'enamel' : 'paint', ...list(b.$color))
				if (b.$foot) { // the dark it stands in
					const s = sheet('shade'), r = 1.5, X = [-b.$foot[1] / 2 - r, -b.$foot[1] / 2, b.$foot[1] / 2, b.$foot[1] / 2 + r], Z = [-b.$foot[2] / 2 - r, -b.$foot[2] / 2, b.$foot[2] / 2, b.$foot[2] / 2 + r], T = [0, .5, .5, 1], id = [], no = [0, 0, 0, 0, 0, 0, 0]
					for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) id.push(s.at(X[i] * c(b.$yaw) + Z[j] * q(b.$yaw) + b.$x - x0, .02, -X[i] * q(b.$yaw) + Z[j] * c(b.$yaw) + b.$z - z0, 0, 1, 0, T[i], T[j], no))
					for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) { const a = i * 4 + j; s.i.push(id[a], id[a + 1], id[a + 4], id[a + 4], id[a + 1], id[a + 5]) }
				}
			}
		}
		let water = null
		if (wet) {
			for (const b of list(Pools.$solids(px, pz))) {
				const k = b.$kind
				if (k === 'floor') { flat(b.$y1 === 0 ? 'tile' : 'mosaic', b, b.$y1, 1, 3, 4); round('mosaic', b, Math.max(b.$y0, b.$y1 - 2.8), b.$y1, b.$mask, 3, b.$y1, 6, [b.$y1 - 2.8, b.$y1]) }
				else if (k === 'ceiling') { flat(b.$wet ? 'wetceiling' : 'tile', b, b.$y0, -1, 3, 6); round('tile', b, b.$y0, b.$y1, b.$mask, 3, b.$y1, 6) }
				else if (k === 'rim') { round('tile', b, -8, b.$y1, 15, 3, b.$y1, 3); round('tile', b, b.$y0, -8, 15, 3, b.$y1, 8); flat('tile', b, b.$y1, 1, 3, 3) }
				else if (k === 'bottom') flat('mosaic', b, b.$y1, 1, 3, 6)
				else if (k === 'arch') { // a wall with a round hole in it
					const r = b.$r, half = b.$depth / 2 - .05, n = 18, s = sheet('tile'), to = b.$across ? (a, y, d) => [b.$x + d, y, b.$z + a] : (a, y, d) => [b.$x + a, y, b.$z + d]
					const put = (a, y, d, na, ny, nd, u, v) => { const p = to(a, y, d), m = b.$across ? [nd, ny, na] : [na, ny, nd]; return s.at(p[0] - x0, p[1], p[2] - z0, m[0], m[1], m[2], u, v, lit(p[0], p[1], p[2], m[0], m[1], m[2])) }
					const tri = (a, b2, c, n) => { const q = i => [s.p[i * 3], s.p[i * 3 + 1], s.p[i * 3 + 2]], A = q(a), E = q(b2).map((v, i) => v - A[i]), F = q(c).map((v, i) => v - A[i]), m = [E[1] * F[2] - E[2] * F[1], E[2] * F[0] - E[0] * F[2], E[0] * F[1] - E[1] * F[0]], g = [s.n[a * 4], s.n[a * 4 + 1], s.n[a * 4 + 2]]; if (m[0] * g[0] + m[1] * g[1] + m[2] * g[2] > 0) s.i.push(a, b2, c); else s.i.push(a, c, b2) }
					const top = b.$y + r + .1
					for (const d of [-1, 1]) for (let i = 0; i < n; i++) {
						const p = [i, i + 1].map(q => { const a = q / n * Math.PI; return [-Math.cos(a) * r, b.$y + Math.sin(a) * r] })
						const q = [put(p[0][0], p[0][1], d * half, 0, 0, d, p[0][0] / 3, (top - p[0][1]) / 3), put(p[1][0], p[1][1], d * half, 0, 0, d, p[1][0] / 3, (top - p[1][1]) / 3), put(p[0][0], top, d * half, 0, 0, d, p[0][0] / 3, 0), put(p[1][0], top, d * half, 0, 0, d, p[1][0] / 3, 0)]
						tri(q[0], q[1], q[2]); tri(q[1], q[3], q[2])
					}
					for (let i = 0; i < n; i++) {
						const e = [i, i + 1].map(q => q / n * Math.PI), q = []
						for (const a of e) for (const d of [-half, 0, half]) q.push(put(-Math.cos(a) * r, b.$y + Math.sin(a) * r, d, Math.cos(a), -Math.sin(a), 0, d / 3, a * r / 3))
						for (const o of [0, 1]) { tri(q[o], q[o + 1], q[o + 3]); tri(q[o + 1], q[o + 4], q[o + 3]) }
					}
				}
			}
			const p = Pools.$of(px, pz), e = p.$n * 6, X0 = p.$px * S, Z0 = p.$pz * S
			water = [Math.max(x0, X0 + 1) - x0, Math.max(z0, Z0 + 1) - z0, Math.min(x0 + S, X0 + e - 1) - x0, Math.min(z0 + S, Z0 + e - 1) - z0, Pools.$water]
		} else {
			// carpet and ceiling: finer where the walls stand, so their shadows fall sharp
			const g = []; for (let i = 0; i < 12; i++) for (const o of [0, .32, 2.6, 6, 9.4, 11.68]) g.push(i * 12 + o); g.push(S)
			const grid = (name, y, ny, wide) => side(sheet(name), g.map(v => v + x0), g.map(v => v + z0), (u, v) => [u, y, v], [0, ny, 0], (u, v) => [u / wide, v * ny / wide])
			const floors = Street.$floors(px, pz) || Finds.$floors(px, pz)
			floor = true
			if (!floors) grid('carpet', 0, 1, 4)
			else for (const f of list(floors)) if (f.$deep || f.$tint || f[5] === 'beige') { const n = 'p_' + f[5], s = sheet(n); side(s, cuts(f[1], f[3], 1.6), cuts(f[2], f[4], 1.6), (u, v) => [u, 0, v], [0, 1, 0], (u, v) => [u / 4, v / 4]); if (f.$deep) round(n, f, -30, 0, 15, 4, 0, 4, [-30, -20, -12, -7, -4, -2, 0]); colour(s, f.$tint ? list(f.$tint) : [255, 255, 255]) } else side(sheet(f[5]), cuts(f[1], f[3], 1.6), cuts(f[2], f[4], 1.6), (u, v) => [u, 0, v], [0, 1, 0], (u, v) => [(u - f[1]) / f[6], (v - f[2]) / f[6]])
			floor = false
			if (Street.$of(px, pz) === 'hall') side(sheet('roof'), cuts(x0, x0 + S, 48), cuts(z0, z0 + S, 48), (u, v) => [u, TOP, v], [0, -1, 0], (u, v) => [u / 14.4, -v / 14.4])
			else
			side(sheet('ceiling'), cuts(find && find.$hole ? find.$x + find.$w : x0, x0 + S, 24), cuts(z0, z0 + S, 24), (u, v) => [u, H, v], [0, -1, 0], (u, v) => [u / 14.4, -v / 14.4])
		}
		const out = {}, move = []
		for (const k in sheets) { const s = sheets[k], o = out[k] = { p: new Float32Array(s.p), n: new Int8Array(s.n), t: new Float32Array(s.t), l: new Uint8Array(s.l), d: new Int8Array(s.d), ...(s.c ? { c: new Uint8Array(s.c) } : {}), i: s.p.length / 3 > 65535 ? new Uint32Array(s.i) : new Uint16Array(s.i) }; for (const q in o) move.push(o[q].buffer) }
		return [{ t: 'piece', px, pz, wet, sheets: out, lamps: L, water }, move]
	}
}
