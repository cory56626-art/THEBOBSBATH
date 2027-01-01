// What the translated game (game.js) stands on in a web page: Luau's tables and numbers, and just enough of Roblox for our own files.
'use strict'
class Many { constructor(v) { this.v = v } }
const own = Object.prototype.hasOwnProperty
const MAP = Symbol('other keys'), MT = Symbol('metatable')
const bad = (what, a) => { throw new Error(what + ' on ' + (a === undefined ? 'nil' : a && a.constructor ? a.constructor.name : typeof a)) }

class V3 {
	constructor(x = 0, y = 0, z = 0) { this.$X = x; this.$Y = y; this.$Z = z }
	get $Magnitude() { return Math.sqrt(this.$X * this.$X + this.$Y * this.$Y + this.$Z * this.$Z) }
	get $Unit() { const m = this.$Magnitude; return new V3(this.$X / m, this.$Y / m, this.$Z / m) }
	$Dot(a, b) { return a.$X * b.$X + a.$Y * b.$Y + a.$Z * b.$Z }
	$Cross(a, b) { return new V3(a.$Y * b.$Z - a.$Z * b.$Y, a.$Z * b.$X - a.$X * b.$Z, a.$X * b.$Y - a.$Y * b.$X) }
	$Lerp(a, b, t) { return new V3(a.$X + (b.$X - a.$X) * t, a.$Y + (b.$Y - a.$Y) * t, a.$Z + (b.$Z - a.$Z) * t) }
}
const v3 = (x, y, z) => new V3(x, y, z)

// position x y z, then the three rows of the turn, as Roblox lists them
class CF {
	constructor(x, y, z, a, b, c, d, e, f, g, h, i) { this.x = x; this.y = y; this.z = z; this.a = a; this.b = b; this.c = c; this.d = d; this.e = e; this.f = f; this.g = g; this.h = h; this.i = i }
	get $X() { return this.x } get $Y() { return this.y } get $Z() { return this.z }
	get $Position() { return v3(this.x, this.y, this.z) }
	get $Rotation() { return new CF(0, 0, 0, this.a, this.b, this.c, this.d, this.e, this.f, this.g, this.h, this.i) }
	get $RightVector() { return v3(this.a, this.d, this.g) }
	get $UpVector() { return v3(this.b, this.e, this.h) }
	get $LookVector() { return v3(-this.c, -this.f, -this.i) }
	mul(o) {
		return new CF(this.x + this.a * o.x + this.b * o.y + this.c * o.z, this.y + this.d * o.x + this.e * o.y + this.f * o.z, this.z + this.g * o.x + this.h * o.y + this.i * o.z,
			this.a * o.a + this.b * o.d + this.c * o.g, this.a * o.b + this.b * o.e + this.c * o.h, this.a * o.c + this.b * o.f + this.c * o.i,
			this.d * o.a + this.e * o.d + this.f * o.g, this.d * o.b + this.e * o.e + this.f * o.h, this.d * o.c + this.e * o.f + this.f * o.i,
			this.g * o.a + this.h * o.d + this.i * o.g, this.g * o.b + this.h * o.e + this.i * o.h, this.g * o.c + this.h * o.f + this.i * o.i)
	}
	turn(v) { return v3(this.a * v.$X + this.b * v.$Y + this.c * v.$Z, this.d * v.$X + this.e * v.$Y + this.f * v.$Z, this.g * v.$X + this.h * v.$Y + this.i * v.$Z) }
	back(v) { return v3(this.a * v.$X + this.d * v.$Y + this.g * v.$Z, this.b * v.$X + this.e * v.$Y + this.h * v.$Z, this.c * v.$X + this.f * v.$Y + this.i * v.$Z) }
	$VectorToWorldSpace(c, v) { return c.turn(v) }
	$VectorToObjectSpace(c, v) { return c.back(v) }
	$Inverse(c) { const p = c.back(v3(-c.x, -c.y, -c.z)); return new CF(p.$X, p.$Y, p.$Z, c.a, c.d, c.g, c.b, c.e, c.h, c.c, c.f, c.i) }
	$ToAxisAngle(c) {
		const q = c.quat(), s = Math.sqrt(q[0] * q[0] + q[1] * q[1] + q[2] * q[2])
		return s < 1e-9 ? new Many([v3(1, 0, 0), 0]) : new Many([v3(q[0] / s, q[1] / s, q[2] / s), 2 * Math.atan2(s, q[3])])
	}
	$ToOrientation(c) { return new Many([Math.asin(Math.max(-1, Math.min(1, -c.f))), Math.atan2(c.c, c.i), Math.atan2(c.d, c.e)]) }
	$GetComponents(c) { return new Many([c.x, c.y, c.z, c.a, c.b, c.c, c.d, c.e, c.f, c.g, c.h, c.i]) }
	$Orthonormalize(c) { return fromQuat(c.x, c.y, c.z, c.quat()) }
	quat() {
		const { a, b, c, d, e, f, g, h, i } = this, t = a + e + i; let q
		if (t > 0) { const s = Math.sqrt(t + 1) * 2; q = [(h - f) / s, (c - g) / s, (d - b) / s, s / 4] }
		else if (a > e && a > i) { const s = Math.sqrt(Math.max(1e-12, 1 + a - e - i)) * 2; q = [s / 4, (b + d) / s, (c + g) / s, (h - f) / s] }
		else if (e > i) { const s = Math.sqrt(Math.max(1e-12, 1 + e - a - i)) * 2; q = [(b + d) / s, s / 4, (f + h) / s, (c - g) / s] }
		else { const s = Math.sqrt(Math.max(1e-12, 1 + i - a - e)) * 2; q = [(c + g) / s, (f + h) / s, s / 4, (d - b) / s] }
		const m = Math.hypot(q[0], q[1], q[2], q[3]); return [q[0] / m, q[1] / m, q[2] / m, q[3] / m]
	}
	$Lerp(p, o, t) {
		if (t === 0) return p
		const q = p.quat(), r = o.quat(); let dot = q[0] * r[0] + q[1] * r[1] + q[2] * r[2] + q[3] * r[3], u = 1 - t, w = t
		const s = dot < 0 ? -1 : 1; dot *= s
		if (dot < 0.9995) { const k = Math.acos(dot), z = Math.sin(k); u = Math.sin(u * k) / z; w = Math.sin(w * k) / z }
		w *= s
		const n = [q[0] * u + r[0] * w, q[1] * u + r[1] * w, q[2] * u + r[2] * w, q[3] * u + r[3] * w], m = Math.hypot(n[0], n[1], n[2], n[3])
		return fromQuat(p.x + (o.x - p.x) * t, p.y + (o.y - p.y) * t, p.z + (o.z - p.z) * t, [n[0] / m, n[1] / m, n[2] / m, n[3] / m])
	}
}
function fromQuat(x, y, z, [i, j, k, w]) {
	return new CF(x, y, z, 1 - 2 * (j * j + k * k), 2 * (i * j - k * w), 2 * (i * k + j * w), 2 * (i * j + k * w), 1 - 2 * (i * i + k * k), 2 * (j * k - i * w), 2 * (i * k - j * w), 2 * (j * k + i * w), 1 - 2 * (i * i + j * j))
}
const ONE = new CF(0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1)
function fromAxis(v, t) { const m = v.$Magnitude, s = Math.sin(t / 2) / m; return fromQuat(0, 0, 0, [v.$X * s, v.$Y * s, v.$Z * s, Math.cos(t / 2)]) }
function columns(p, x, y, z) { return new CF(p.$X, p.$Y, p.$Z, x.$X, y.$X, z.$X, x.$Y, y.$Y, z.$Y, x.$Z, y.$Z, z.$Z) }
const CFrame = {
	$new(x, y, z, ...m) {
		if (x === undefined) return ONE
		if (x instanceof V3) return new CF(x.$X, x.$Y, x.$Z, 1, 0, 0, 0, 1, 0, 0, 0, 1)
		if (m.length === 4) { const n = Math.hypot(...m); return fromQuat(x, y, z, m.map(q => q / n)) }
		return m.length ? new CF(x, y, z, ...m) : new CF(x, y, z, 1, 0, 0, 0, 1, 0, 0, 0, 1)
	},
	$Angles(x, y, z) {
		const a = Math.cos(x), b = Math.sin(x), c = Math.cos(y), d = Math.sin(y), e = Math.cos(z), f = Math.sin(z)
		return new CF(0, 0, 0, c * e, -c * f, d, a * f + b * d * e, a * e - b * d * f, -b * c, b * f - a * d * e, b * e + a * d * f, a * c)
	},
	$fromAxisAngle: fromAxis,
	$fromMatrix(p, x, y, z) { return columns(p, x, y, z || x.$Cross(x, y).$Unit) },
	$lookAt(p, at, up = v3(0, 1, 0)) {
		const z = R.sub(p, at).$Unit; let x = up.$Cross(up, z); x = x.$Magnitude < 1e-6 ? v3(1, 0, 0) : x.$Unit
		return columns(p, x, z.$Cross(z, x), z)
	},
	$identity: ONE,
}

const HASH = [151, 160, 137, 91, 90, 15, 131, 13, 201, 95, 96, 53, 194, 233, 7, 225, 140, 36, 103, 30, 69, 142, 8, 99, 37, 240, 21, 10, 23, 190, 6, 148, 247, 120, 234, 75, 0, 26, 197, 62, 94, 252, 219, 203, 117, 35, 11, 32, 57, 177, 33, 88, 237, 149, 56, 87, 174, 20, 125, 136, 171, 168, 68, 175, 74, 165, 71, 134, 139, 48, 27, 166, 77, 146, 158, 231, 83, 111, 229, 122, 60, 211, 133, 230, 220, 105, 92, 41, 55, 46, 245, 40, 244, 102, 143, 54, 65, 25, 63, 161, 1, 216, 80, 73, 209, 76, 132, 187, 208, 89, 18, 169, 200, 196, 135, 130, 116, 188, 159, 86, 164, 100, 109, 198, 173, 186, 3, 64, 52, 217, 226, 250, 124, 123, 5, 202, 38, 147, 118, 126, 255, 82, 85, 212, 207, 206, 59, 227, 47, 16, 58, 17, 182, 189, 28, 42, 223, 183, 170, 213, 119, 248, 152, 2, 44, 154, 163, 70, 221, 153, 101, 155, 167, 43, 172, 9, 129, 22, 39, 253, 19, 98, 108, 110, 79, 113, 224, 232, 178, 185, 112, 104, 218, 246, 97, 228, 251, 34, 242, 193, 238, 210, 144, 12, 191, 179, 162, 241, 81, 51, 145, 235, 249, 14, 239, 107, 49, 192, 214, 31, 181, 199, 106, 157, 184, 84, 204, 176, 115, 121, 50, 45, 127, 4, 150, 254, 138, 236, 205, 93, 222, 114, 67, 29, 24, 72, 243, 141, 128, 195, 78, 66, 215, 61, 156, 180, 151]
const GRAD = [[1, 1, 0], [-1, 1, 0], [1, -1, 0], [-1, -1, 0], [1, 0, 1], [-1, 0, 1], [1, 0, -1], [-1, 0, -1], [0, 1, 1], [0, -1, 1], [0, 1, -1], [0, -1, -1], [1, 1, 0], [0, -1, 1], [-1, 1, 0], [0, -1, -1]]

class Iter {
	constructor(t) { this.t = t; this.i = 0; this.list = null; this.k = undefined; this.v = undefined }
	next() {
		const t = this.t
		if (!this.list) {
			while (++this.i < t.length) { const v = t[this.i]; if (v !== undefined) { this.k = this.i; this.v = v; this.any = true; return true } }
			this.list = []; this.j = 0
			if (t[0] !== undefined) this.list.push(0)
			// a list has nothing else in it; only a table without one can have names
			if (!this.any) for (const k of Object.keys(t)) if (k[0] === '$' && t[k] !== undefined) this.list.push(k)
			if (t[MAP]) for (const k of t[MAP].keys()) this.list.push(k)
		}
		while (this.j < this.list.length) {
			const k = this.list[this.j++]
			if (k === 0) { this.k = 0; this.v = t[0] } else if (typeof k === 'string') { this.k = k.slice(1); this.v = t[k] } else { this.k = k; this.v = t[MAP].get(k) }
			if (this.v !== undefined) return true
		}
		return false
	}
}

const R = {
	Many,
	one: x => x instanceof Many ? x.v[0] : x,
	all: x => x instanceof Many ? x.v : x === undefined ? [] : [x],
	T: x => x !== undefined && x !== false && x !== null,
	get(t, k) { return typeof k === 'number' ? t[k] : typeof k === 'string' ? t['$' + k] : k === undefined ? undefined : t[MAP] && t[MAP].get(k) },
	set(t, k, v) {
		if (typeof k === 'number') { if (v === undefined && k === t.length - 1 && k > 0) { t.length = k; while (t.length > 1 && t[t.length - 1] === undefined) t.length-- } else if (v !== undefined || k < t.length) t[k] = v }
		else if (typeof k === 'string') t['$' + k] = v
		else { const m = t[MAP] || (t[MAP] = new Map()); if (v === undefined) m.delete(k); else m.set(k, v) }
	},
	table(t, l) { for (const [k, v] of l) R.set(t, k, v); return t },
	len(t) { if (typeof t === 'string') return t.length; let n = t.length - 1; while (n > 0 && t[n] === undefined) n--; return n },
	push(t, v) { const n = R.len(t) + 1; if (n === t.length) t.push(v); else t[n] = v },
	iter: t => new Iter(t),
	add: (a, b) => typeof a === 'number' ? a + b : a instanceof V3 ? v3(a.$X + b.$X, a.$Y + b.$Y, a.$Z + b.$Z) : a instanceof CF ? new CF(a.x + b.$X, a.y + b.$Y, a.z + b.$Z, a.a, a.b, a.c, a.d, a.e, a.f, a.g, a.h, a.i) : bad('+', a),
	sub: (a, b) => typeof a === 'number' ? a - b : a instanceof V3 ? v3(a.$X - b.$X, a.$Y - b.$Y, a.$Z - b.$Z) : a instanceof CF ? new CF(a.x - b.$X, a.y - b.$Y, a.z - b.$Z, a.a, a.b, a.c, a.d, a.e, a.f, a.g, a.h, a.i) : bad('-', a),
	mul(a, b) {
		if (typeof a === 'number') return typeof b === 'number' ? a * b : b instanceof V3 ? v3(a * b.$X, a * b.$Y, a * b.$Z) : bad('number *', b)
		if (a instanceof CF) return b instanceof CF ? a.mul(b) : R.add(a.turn(b), a.$Position)
		if (a instanceof V3) return typeof b === 'number' ? v3(a.$X * b, a.$Y * b, a.$Z * b) : v3(a.$X * b.$X, a.$Y * b.$Y, a.$Z * b.$Z)
		bad('*', a)
	},
	div: (a, b) => typeof a === 'number' ? a / b : a instanceof V3 ? typeof b === 'number' ? v3(a.$X / b, a.$Y / b, a.$Z / b) : v3(a.$X / b.$X, a.$Y / b.$Y, a.$Z / b.$Z) : bad('/', a),
	neg: a => typeof a === 'number' ? -a : a instanceof V3 ? v3(-a.$X, -a.$Y, -a.$Z) : bad('-', a),
	mod: (a, b) => a - Math.floor(a / b) * b,
	str: x => typeof x === 'string' ? x : x === undefined ? 'nil' : String(x),
	clamp: (x, a, b) => x < a ? a : x > b ? b : x,
	rad: x => x * Math.PI / 180, deg: x => x * 180 / Math.PI,
	round: x => Math.sign(x) * Math.floor(Math.abs(x) + 0.5),
	log: (x, b) => b === undefined ? Math.log(x) : Math.log(x) / Math.log(b),
	random: (a, b) => a === undefined ? Math.random() : b === undefined ? 1 + Math.floor(Math.random() * a) : a + Math.floor(Math.random() * (b - a + 1)),
	noise(x, y = 0, z = 0) {
		const fade = t => t * t * t * (t * (t * 6 - 15) + 10), mix = (t, a, b) => a + t * (b - a), g = (h, x, y, z) => { const q = GRAD[h & 15]; return q[0] * x + q[1] * y + q[2] * z }
		const X = Math.floor(x), Y = Math.floor(y), Z = Math.floor(z), i = X & 255, j = Y & 255, k = Z & 255, a = x - X, b = y - Y, c = z - Z, u = fade(a), v = fade(b), w = fade(c), p = HASH
		const A = (p[i] + j) & 255, AA = (p[A] + k) & 255, AB = (p[A + 1] + k) & 255, B = (p[i + 1] + j) & 255, BA = (p[B] + k) & 255, BB = (p[B + 1] + k) & 255
		return mix(w, mix(v, mix(u, g(p[AA], a, b, c), g(p[BA], a - 1, b, c)), mix(u, g(p[AB], a, b - 1, c), g(p[BB], a - 1, b - 1, c))), mix(v, mix(u, g(p[AA + 1], a, b, c - 1), g(p[BA + 1], a - 1, b, c - 1)), mix(u, g(p[AB + 1], a, b - 1, c - 1), g(p[BB + 1], a - 1, b - 1, c - 1))))
	},
}
// {a: 1, b: [x, y]} the way the game's own files write it
const lua = x => {
	if (x === null) return undefined
	if (Array.isArray(x)) return [undefined, ...x.map(lua)]
	if (typeof x === 'object' && x.constructor === Object) { const t = [undefined]; for (const k in x) t['$' + k] = lua(x[k]); return t }
	return x
}

// strings
const pattern = p => new RegExp(p, 'g')
Object.assign(String.prototype, {
	$gsub(s, p, w) { let n = 0; const o = s.replace(pattern(p), () => { n++; return w }); return new Many([o, n]) },
	$find(s, p) { const i = s.search(new RegExp(p)); return i < 0 ? undefined : new Many([i + 1, i + 1]) },
	$sub(s, i, j = -1) { const n = s.length; if (i < 0) i = Math.max(1, n + i + 1); if (j < 0) j = n + j + 1; return s.slice(Math.max(0, i - 1), j) },
})

// the files of the game: script.Parent.X, require
class Path { constructor(l) { this.l = l } }
R.stock = {} // things that stand ready in ReplicatedStorage
const node = l => new Proxy(new Path(l), {
	get(p, k) {
		if (typeof k !== 'string' || k[0] !== '$') return p[k]
		if (k === '$WaitForChild' || k === '$FindFirstChild') return (_, n) => R.stock[n] || node([...l, n])
		return node(k === '$Parent' ? l.slice(0, -1) : [...l, k.slice(1)])
	},
})
const loaded = {}
function load(name) {
	if (!(name in loaded)) { if (!M[name]) throw new Error('no such file: ' + name); loaded[name] = R.one(M[name](node(name.split('/')))) }
	return loaded[name]
}
const clean = l => { const i = l.lastIndexOf('ReplicatedStorage'); return (i >= 0 ? l.slice(i + 1) : l).map(s => s === 'Shared' ? 'shared' : s).join('/') }

const KIND = { Part: 'BasePart', MeshPart: 'BasePart', Bone: 'Attachment' }
class Inst {
	constructor(kind) { this.kind = kind; this.kids = []; this.up = undefined; this.at = {}; this.$Name = kind; this.$ClassName = kind }
	get $Parent() { return this.up }
	set $Parent(p) { if (this.up) this.up.kids.splice(this.up.kids.indexOf(this), 1); this.up = p; if (p) p.kids.push(this) }
	get $Position() { return this.$CFrame.$Position }
	$IsA(s, k) { return s.kind === k || KIND[s.kind] === k }
	$WaitForChild(s, n) { return s.$FindFirstChild(s, n) }
	$FindFirstChild(s, n, deep) { for (const c of s.kids) { if (c.$Name === n) return c; if (deep) { const q = c.$FindFirstChild(c, n, true); if (q) return q } } }
	$FindFirstChildOfClass(s, k) { return s.kids.find(c => c.kind === k) }
	$GetChildren(s) { return [undefined, ...s.kids] }
	$GetDescendants(s) { const o = [undefined], go = i => { for (const c of i.kids) { o.push(c); go(c) } }; go(s); return o }
	$SetAttribute(s, k, v) { s.at[k] = v }
	$GetAttribute(s, k) { return s.at[k] }
	$PivotTo(s, c) { s.$CFrame = c }
	$Destroy(s) { for (const c of [...s.kids]) c.$Destroy(c); s.$Parent = undefined; s.dead = true }
	$Clone(s) {
		const c = new Inst(s.kind)
		for (const k of Object.keys(s)) if (k[0] === '$') c[k] = s[k]
		c.at = { ...s.at }
		for (const k of s.kids) { const q = k.$Clone(k); q.$Parent = c }
		return c
	}
}
const workspace = new Inst('Workspace')
workspace.$GetServerTimeNow = () => (performance.timeOrigin + performance.now()) / 1000
workspace.$BulkMoveTo = (_, parts, at) => { for (let i = 1; i < parts.length; i++) parts[i].$CFrame = at[i] }

class Random { $NextNumber(_, a = 0, b = 1) { return a + Math.random() * (b - a) } $NextInteger(_, a, b) { return a + Math.floor(Math.random() * (b - a + 1)) } }
const dv = b => b.v || (b.v = new DataView(b.buffer))
const G = {
	$pcall: (f, ...a) => { try { const v = f(...a); return [true].concat(Array.isArray(v) ? v : [v]) } catch (e) { return [false, String(e)] } },
	$CFrame: CFrame, $Instance: { $new: k => new Inst(k) }, $workspace: workspace,
	$Vector3: { $new: v3, $zero: v3(0, 0, 0), $one: v3(1, 1, 1), $xAxis: v3(1, 0, 0), $yAxis: v3(0, 1, 0), $zAxis: v3(0, 0, 1) },
	$NumberRange: { $new: (a, b) => ({ a, b }) }, $Random: { $new: () => new Random() },
	$game: { $GetService: (_, n) => n === 'ReplicatedStorage' ? node([n]) : n === 'Workspace' ? workspace : Services[n] },
	$require: p => load(clean(p.l)),
	$Enum: new Proxy({}, { get: (_, a) => new Proxy({}, { get: (_, b) => a.slice(1) + '.' + b.slice(1) }) }),
	$os: { $clock: () => performance.now() / 1000 },
	$rawget: (t, k) => own.call(t, k) ? t[k] : undefined, $rawset: (t, k, v) => { Object.defineProperty(t, k, { value: v, writable: true, enumerable: true, configurable: true }); return t },
	$setmetatable(t, m) {
		if (m.$__call) return Object.setPrototypeOf((...a) => m.$__call(undefined, ...a), t)
		const i = m.$__index
		if (typeof i === 'function') Object.setPrototypeOf(t, new Proxy(Array.prototype, {
			get(_, k, me) { return typeof k === 'string' && k >= '0' && k <= '9a' ? i(me, +k) : Array.prototype[k] },
			set(_, k, v, me) { Object.defineProperty(me, k, { value: v, writable: true, enumerable: true, configurable: true }); return true },
		}))
		else if (i) Object.setPrototypeOf(t, i)
		return t
	},
	$table: {
		$create: (n, v) => { const t = new Array(n + 1).fill(v); t[0] = undefined; if (v === undefined) t.length = 1; return t },
		$insert(t, i, v) { t.length = R.len(t) + 1; t.splice(i, 0, v) },
		$remove(t, i) { const n = R.len(t); if (n === 0) return undefined; t.length = n + 1; if (i === undefined) return t.pop(); return i > n ? undefined : t.splice(i, 1)[0] },
		$clone: t => { const o = t.slice(); for (const k of Object.keys(t)) if (k[0] === '$') o[k] = t[k]; return o },
		$clear(t) { t.length = 1; t[0] = undefined; for (const k of Object.keys(t)) if (k[0] === '$') delete t[k]; delete t[MAP] },
		$concat: (t, s = '') => t.slice(1).join(s), $find: (t, v) => { const i = t.indexOf(v, 1); return i < 0 ? undefined : i },
		$sort(t, f) { const a = t.slice(1).sort(f ? (p, q) => f(p, q) ? -1 : f(q, p) ? 1 : 0 : (p, q) => p < q ? -1 : p > q ? 1 : 0); for (let i = 0; i < a.length; i++) t[i + 1] = a[i] },
	},
	$string: {
		$byte: (s, i = 1, j = i) => { if (i === j) return i > s.length ? undefined : s.charCodeAt(i - 1); const o = []; for (let k = i; k <= Math.min(j, s.length); k++) o.push(s.charCodeAt(k - 1)); return new Many(o) },
		$format(f, ...a) { let i = 0; return f.replace(/%(0?)(\d*)(?:\.(\d+))?([dfsx%])/g, (_, z, w, p, k) => { if (k === '%') return '%'; const v = a[i++]; let s = k === 'f' ? v.toFixed(p === undefined ? 6 : +p) : k === 'd' ? String(Math.trunc(v)) : R.str(v); while (s.length < +w) s = (z || ' ') + s; return s }) },
		$sub: (s, i, j) => s.$sub(s, i, j),
	},
	$bit32: { $bxor: (a, b) => (a ^ b) >>> 0, $band: (a, b) => (a & b) >>> 0, $bor: (a, b) => (a | b) >>> 0, $rshift: (a, n) => a >>> n, $lshift: (a, n) => (a << n) >>> 0 },
	$buffer: {
		$create: n => new Uint8Array(n), $fill: (b, o, v, n = b.length - o) => b.fill(v, o, o + n), $readu8: (b, i) => b[i], $writeu8: (b, i, v) => { b[i] = v },
		$readi16: (b, i) => dv(b).getInt16(i, true), $readf32: (b, i) => dv(b).getFloat32(i, true), $readf64: (b, i) => dv(b).getFloat64(i, true),
		$writef32: (b, i, v) => dv(b).setFloat32(i, v, true), $writef64: (b, i, v) => dv(b).setFloat64(i, v, true), $writei16: (b, i, v) => dv(b).setInt16(i, v, true),
	},
	$task: { $wait() { throw new Error('nobody may wait here') }, $spawn(f) { f() } },
	$math: { $rad: R.rad, $sin: Math.sin, $cos: Math.cos, $pi: Math.PI, $abs: Math.abs, $max: Math.max, $min: Math.min }, $Color3: { $new: (r, g, b) => [r, g, b], $fromRGB: (r, g, b) => [r / 255, g / 255, b / 255] },
}
const Services = { SoundService: new Inst('SoundService'), Players: {}, RunService: {}, UserInputService: { $InputBegan: { $Connect() { } } } }
