// Everything you see: three.js, our own shaders, the light worked out by baker.js
'use strict'
const Draw = canvas => {
	const T = THREE, gl = new T.WebGLRenderer({ canvas, antialias: true, powerPreference: 'high-performance' })
	gl.outputColorSpace = T.LinearSRGBColorSpace; T.ColorManagement.enabled = false; gl.autoClear = true
	const scene = new T.Scene(), cam = new T.PerspectiveCamera(66, 1, .08, 560); cam.matrixAutoUpdate = false
	const U = { fog: { value: new T.Color() }, gone: { value: 330 }, amb: { value: new T.Color() }, over: { value: 1.07 }, eye: { value: new T.Vector3() }, time: { value: 0 }, lamps: { value: 1 }, wet: { value: 0 }, rip: { value: new T.Vector3() }, mir: { value: 1 }, suns: { value: Array.from({ length: 6 }, () => new T.Vector4(0, -99, 0, 1)) }, tp: { value: new T.Vector3() }, td: { value: new T.Vector3(0, 0, -1) }, ton: { value: 0 } }
	const pics = {}, pic = (n, o = {}) => pics[n] || (pics[n] = (() => { const t = new T.TextureLoader().load('t/' + n, () => { t.ready = true }); t.flipY = false; t.wrapS = t.wrapT = o.clamp ? T.ClampToEdgeWrapping : T.RepeatWrapping; t.anisotropy = o.clamp ? 1 : 8; t.colorSpace = T.NoColorSpace; return t })())
	const COMMON = `
precision highp float; uniform vec3 rip; uniform float mir; uniform vec4 suns[6]; uniform vec3 fog, amb, eye; uniform float gone, over, time, lamps, wet, ton; uniform vec3 tp, td;
// your flashlight: a hard bright middle and a wide faint edge
vec3 beam(vec3 w, vec3 N) { vec3 v = tp - w; float d = length(v); v /= d; float a = dot(-v, td), near = clamp(1. - d / 60., 0., 1.), k = smoothstep(.962, .972, a) * 4.5 * near * near / (1. + d * d * .0012) + smoothstep(.76, .95, a) * .9 * pow(clamp(1. - d / 34., 0., 1.), 2.); return vec3(1., .905, .672) * k * ton * clamp(dot(N, v), 0., 1.); }
vec3 lin(vec3 c) { return c * (c * (c * .305306011 + .682171111) + .012522878); }
vec3 show(vec3 c, float d) { c *= over; c = mix(c, fog, clamp((d - 20.) / (gone - 20.), 0., 1.)); c = max(c, 0.); vec3 s = 1.055 * pow(c, vec3(.41666)) - .055; s = mix(c * 12.92, s, step(.0031308, c)); return clamp((s - .5) * 1.05 + .5, 0., 1.); }
`
	const ROOM_V = `
attribute vec4 l; attribute vec4 d;
#ifdef PAINT
attribute vec3 c; varying vec3 col;
#endif
 varying vec2 t; varying vec3 n, w, dir; varying vec4 e;
void main() {
#ifdef PAINT
	col = c;
#endif
	t = uv; n = normal; dir = d.xyz; e = l; vec4 p = modelMatrix * vec4(position, 1.); w = p.xyz; gl_Position = projectionMatrix * viewMatrix * p; }`
	const ROOM_F = COMMON + `
uniform sampler2D map, bump, dirt, waves; uniform vec2 much; uniform float flick, shine, wide; uniform vec3 tint; varying vec2 t; varying vec3 n, w, dir; varying vec4 e;
#ifdef PAINT
varying vec3 col;
#endif
float caustic(vec2 p) { float a = texture2D(waves, p / 21. + vec2(time * .013, time * .009)).a, b = texture2D(waves, p / 21. * 1.13 + vec2(-time * .011, time * .015)).a; return a * b * 2.6; }
void main() {
	vec3 N = normalize(n), V = eye - w; float far = length(V); V /= far;
	#ifdef PAINT
	vec4 pic = texture2D(map, t); vec3 a = lin(col) * lin(pic.rgb);
	#else
	vec4 pic = texture2D(map, t); vec3 a = lin(pic.rgb) * tint;
	#endif
	#ifdef DIRT
	vec4 g = texture2D(dirt, t * much); a = mix(a, lin(g.rgb), g.a);
	#endif
	#ifdef GLOOM
	a = mix(a, vec3(.020, .015, .004), pow(clamp((w.y / 48.15 - .2) / .8, 0., 1.), 1.15) * .84);
	#endif
	bool lying = abs(N.y) > .5; vec3 X = lying ? vec3(1., 0., 0.) : normalize(vec3(N.z, 0., -N.x)), Y = lying ? vec3(0., 0., -sign(N.y)) : cross(N, X);
	vec3 q = texture2D(bump, t).xyz * 2. - 1.; float fade = clamp(1.6 - far / 60., .25, 1.); vec3 M = normalize(N * max(q.z, .1) + (X * q.x + Y * q.y) * fade * 1.25);
	vec3 E = e.rgb * e.rgb * 4. + e.a * e.a * 4. * flick * vec3(1., .904, .682); E *= lamps;
	vec3 L = length(dir) > .1 ? normalize(dir) : N; float bend = clamp(max(dot(M, L), 0.) / max(dot(N, L), .22), 0., 2.2);
	vec3 A = amb * (1. + .35 * (dot(M, N) - 1.) * 4.);
	vec3 c = a * (A + E * bend + beam(w, M));
	#ifdef POOL
	// daylight through a hole with bars across it, the way it falls in the game (Pools.sun)
	for (int i = 0; i < 6; i++) { vec4 s = suns[i]; vec3 S = s.xyz - vec3(4., -14., 2.4), D = S - w; if (w.y > s.y - .2) continue; vec2 P = abs((w + D * ((s.y - w.y) / D.y)).xz - s.xz); float m = max(P.x, P.y), far = length(D), b = .03 + far * .0022, k = far / 60.;
		float hit = smoothstep(s.w + b, s.w - b, m) * smoothstep(.13 - b, .13 + b, abs(P.x - s.w / 3.)) * smoothstep(.13 - b, .13 + b, abs(P.y - s.w / 3.)); k = max(0., 1. - k * k * k * k); c += a * hit * max(0., dot(M, D / far)) * 1.3 * 1.38 * k * k * vec3(1., .925, .77); }
	#endif
	vec3 h = normalize(L + V); float sp = pow(max(dot(M, h), 0.), shine > .5 ? 90. : shine > .1 ? 34. : 14.) * (shine > .5 ? 1.1 : shine > .1 ? shine : .05); c += E * sp * (.25 + .75 * pow(1. - max(dot(M, V), 0.), 3.));
	#ifdef POOL
	float fr = pow(1. - max(dot(M, V), 0.), 4.); c += (amb * .35 + E * .25) * fr * .5 * step(-.55, w.y);
	if (w.y < -.55) { float down = -.55 - w.y, way = down + down / max(.12, V.y); c += a * caustic(w.xz) * (vec3(.75, 1., .95) * amb + E * .7) * .9 * step(.5, N.y); c *= exp(-way * vec3(.13, .028, .03)); c += vec3(.0, .05, .05) * (1. - exp(-way * .05)); }
	#ifdef WETCEIL
	c += caustic(w.xz) * rip * .8;
	#endif
	if (abs(N.y) < .5 && w.y > -.6) c += caustic(vec2(dot(w, X), w.y * 1.0)) * rip * pow(clamp(1. - (w.y + .6) / 9., 0., 1.), 1.4) * .9;
	#endif
	#ifdef GLASS
	vec3 R = reflect(-V, N); if (R.y > .001) { vec2 q = w.xz + R.xz * (9.15 - w.y) / R.y, m = (floor(q / 12.) + .5) * 12.; m = vec2((floor(m.x / 3.6) + .5) * 3.6, (floor(m.y / 1.8) + .5) * 1.8); vec2 d = abs(q - m) - vec2(1.71, .81); float f = .38 + .5 * pow(1. - max(dot(N, V), 0.), 2.); c += (max(d.x, d.y) < 0. ? vec3(1.5, 1.45, 1.3) : vec3(.05, .045, .03)) * f * step(1008., q.y); }
	#endif
	#ifdef WIRE
	gl_FragColor = vec4(show(c, far), pic.a);
	#else
	gl_FragColor = vec4(show(c, far), 1.);
	#endif
}`
	const uni = o => ({ ...U, ...o })
	const room = (map, bump, tint, o = {}) => new T.ShaderMaterial({ vertexShader: ROOM_V, fragmentShader: ROOM_F, uniforms: uni({ map: { value: pic(map) }, bump: { value: pic(bump) }, dirt: { value: o.dirt ? pic(o.dirt) : null }, waves: { value: o.pool ? pic('shimmer.png') : null }, much: { value: new T.Vector2(...(o.much || [1, 1])) }, flick: { value: 1 }, shine: { value: o.shine || 0 }, wide: { value: 3 }, tint: { value: new T.Color(...tint) } }), defines: { ...(o.dirt ? { DIRT: 1 } : {}), ...(o.pool ? { POOL: 1 } : {}), ...(o.wet ? { WETCEIL: 1 } : {}), ...(o.has ? { [o.has]: 1 } : {}) }, ...(o.has === 'WIRE' ? { transparent: true, side: T.DoubleSide } : {}) })
	const flat = (frag, o = {}) => new T.ShaderMaterial({ vertexShader: 'varying vec2 t; varying vec3 w; attribute float kind; varying float k; void main() { t = uv; k = kind; vec4 p = modelMatrix * vec4(position, 1.); w = p.xyz; gl_Position = projectionMatrix * viewMatrix * p; }', fragmentShader: COMMON + frag, uniforms: uni(o.u || {}), transparent: true, depthWrite: false, side: T.DoubleSide, polygonOffset: true, polygonOffsetFactor: o.off || -1, polygonOffsetUnits: -2 })
	const LOOK = {
		wall: room('wall.jpg', 'wall_n.jpg', [1, 1, 1], { dirt: 'grime.png', much: [.25, 3 / 9.15] }), trim: room('white.png', 'flat.png', [.5, .43, .25]),
		carpet: room('carpet.jpg', 'carpet_n.jpg', [1, 1, 1], { dirt: 'stains.png', much: [4 / 36, 4 / 36] }), ceiling: room('ceiling.jpg', 'ceiling_n.jpg', [1, 1, 1], { dirt: 'damp.png', much: [14.4 / 48, 14.4 / 48] }),
		tall: room('wall.jpg', 'wall_n.jpg', [1, 1, 1], { dirt: 'grime.png', much: [.25, 3 / 48.15], has: 'GLOOM' }), roof: room('ceiling.jpg', 'ceiling_n.jpg', [.035, .028, .010]), mustard: room('mustard.jpg', 'carpet_n.jpg', [1, 1, 1], { dirt: 'stains.png', much: [4 / 36, 4 / 36] }),
		asphalt: room('asphalt.jpg', 'asphalt_n.jpg', [1, 1, 1], { dirt: 'stains.png', much: [8 / 36, 8 / 36] }), concrete: room('concrete.jpg', 'concrete_n.jpg', [1, 1, 1], { shine: .45 }), turf: room('turf.jpg', 'turf_n.jpg', [1, 1, 1]), boards: room('boards.jpg', 'boards_n.jpg', [1, 1, 1]),
		wire: room('wire.png', 'flat.png', [1, 1, 1], { has: 'WIRE' }), window: room('window.jpg', 'flat.png', [1, 1, 1], { has: 'GLASS' }), paint: room('white.png', 'flat.png', [1, 1, 1], { has: 'PAINT', shine: .2 }), enamel: room('enamel.jpg', 'enamel_n.jpg', [1, 1, 1], { has: 'PAINT', shine: .5 }), glow: flat('varying vec3 w; void main() { gl_FragColor = vec4(show(vec3(1.6, 1.15, .5), distance(eye, w) * .6), 1.); }'),
		...Object.fromEntries([['wall', 'wall_n'], ['carpet', 'carpet_n'], ['beige', 'carpet_n'], ['olive', 'wall_n'], ['plaster', 'plaster_n'], ['wood', 'wood_n'], ['cloth', 'cloth_n']].map(([k, n]) => ['p_' + k, room(k + '.jpg', n + '.jpg', [1, 1, 1], { has: 'PAINT', shine: k === 'wood' ? .25 : 0, ...(k === 'beige' ? { dirt: 'stains.png', much: [4 / 36, 4 / 36] } : {}) })])),
		dim: room('ceiling.jpg', 'ceiling_n.jpg', [.16, .125, .07]),
		green: flat('varying vec3 w; void main() { gl_FragColor = vec4(show(vec3(.12, 1.15, .24), distance(eye, w) * .5), 1.); }'),
		tile: room('tile.jpg', 'tile_n.jpg', [1, 1, 1], { pool: 1, shine: 1 }), mosaic: room('mosaic.jpg', 'mosaic_n.jpg', [1, 1, 1], { pool: 1, shine: 1 }), wetceiling: room('tile.jpg', 'tile_n.jpg', [1, 1, 1], { pool: 1, shine: 1, wet: 1 }),
		shade: flat('varying vec2 t; varying vec3 w; void main() { vec2 d = abs(t - .5) * 2.; float r = clamp(1. - length(d), 0., 1.); gl_FragColor = vec4(0., 0., 0., .6 * pow(r, 2.2)); }', { off: -2 }),
	}
	const lampU = { lens: { value: pic('lens.png', { clamp: 1 }) }, flick: { value: 1 } }
	const LAMP = new T.ShaderMaterial({ vertexShader: 'attribute float kind; varying float k; varying vec2 t; varying vec3 w; void main() { t = uv; k = kind; vec4 p = modelMatrix * vec4(position, 1.); w = p.xyz; gl_Position = projectionMatrix * viewMatrix * p; }', fragmentShader: COMMON + 'uniform sampler2D lens; uniform float flick; varying float k; varying vec2 t; varying vec3 w; void main() { float on = k > 1.5 && k < 2.5 ? flick : k > .5 ? 1. : 0.; on *= mix(1., min(lamps, 1.2), .6); vec3 c; if (k > 2.5) { vec2 e = min(t, 1. - t); float rim = smoothstep(.0, .02, min(e.x, e.y)); c = (k > 7.5 ? vec3(1.5, 1.6, 1.68) * step(.022, abs(abs(t.x - .5) - .1667)) * step(.022, abs(abs(t.y - .5) - .1667)) + .05 : k > 6.5 ? vec3(1.9, 1.05, .35) : k > 5.5 ? vec3(.17, .19, .18) : k > 4.5 ? vec3(1.9, 1.82, 1.6) : k > 3.5 ? vec3(.55, 1.5, 1.4) : vec3(.95, 1.02, 1.)) * (.4 + .6 * rim) * on; } else c = lin(texture2D(lens, t).rgb) * mix(vec3(.22, .21, .17), vec3(1.9, 1.85, 1.7), on); gl_FragColor = vec4(show(c, distance(eye, w) * .7), 1.); }', uniforms: uni(lampU), side: T.DoubleSide })
	const HALO = flat('uniform float flick; varying vec2 t; varying vec3 w; varying float k; void main() { float on = k > 1.5 ? flick : 1.; float r = length((t - .5) * 2.); float a = .8 * pow(clamp(1. - r, 0., 1.), 2.) * on * min(lamps, 1.2) * clamp(1. - distance(eye, w) / 220., 0., 1.); gl_FragColor = vec4(1., .955, .8, a); }', { u: { flick: lampU.flick } })
	const WATER = flat(`varying vec2 t; varying vec3 w; varying float k;
vec2 hill(vec2 p) { vec2 g = vec2(0.); g += .010 * vec2(1., .35) * cos(dot(p, vec2(1., .35)) * 1.3 + time * 1.1); g += .008 * vec2(-.5, 1.) * cos(dot(p, vec2(-.5, 1.)) * 2.1 + time * 1.4); g += .007 * vec2(.8, -.9) * cos(dot(p, vec2(.8, -.9)) * 3.3 - time * 1.9); return g; }
void main() { vec3 V = eye - w; float far = length(V); V /= far; vec2 g = hill(w.xz) * clamp(40. / far, .15, 1.); vec3 N = normalize(vec3(-g.x, 1., -g.y)); float c = max(dot(N, V), 0.), f = .02 + .98 * pow(1. - c, 5.); vec3 R = reflect(-V, N);
	vec2 q = w.xz + R.xz / max(R.y, .06) * 18.; vec2 s = abs(fract(q / 24.) - .5) * 24.; float soft = .25 + length(q - w.xz) * .02; float lamp = mir * smoothstep(2.6 + soft, 2.6 - soft, max(s.x, s.y)) * exp(-length(q - w.xz) / 160.); vec2 j = abs(fract(q / 1.5) - .5); float line = smoothstep(.46, .5, max(j.x, j.y)) * exp(-length(q - w.xz) / 40.);
	vec3 sky = amb * (.75 - .18 * line) + lamp * 1.1; gl_FragColor = vec4(show(mix(amb * vec3(.35, .8, .8), sky, clamp(f * 1.6, 0., 1.)), far * .6), clamp(.10 + f * 1.25, 0., .93)); }`, { off: 0 })
	WATER.depthTest = true; WATER.polygonOffset = false
	const pieces = new Map()
	// the air the daylight falls through: two soft sheets across each other
	const SHAFT = flat('varying vec2 t; varying vec3 w; void main() { vec2 q = 1. - pow(abs(t * 2. - 1.), vec2(2.)); gl_FragColor = vec4(.86, .94, 1., .11 * pow(q.x, 1.6) * pow(q.y, .8)); }', { off: 0 }); SHAFT.side = T.DoubleSide; SHAFT.blending = T.AdditiveBlending; SHAFT.polygonOffset = false
	const shaft = (x, y, z, w) => { const p = [], t = [], k = [], n = [], W = w * (1 + y / 14), X = x + 4 * y / 14, Z = z + 2.4 * y / 14; for (const [a, b] of [[1, 0], [0, 1], [.7, .7], [.7, -.7]]) { const o = p.length / 3; p.push(x - a * w, y, z - b * w, x + a * w, y, z + b * w, X - a * W, 0, Z - b * W, X + a * W, 0, Z + b * W); t.push(0, 0, 1, 0, 0, 1, 1, 1); k.push(0, 0, 0, 0); n.push(o, o + 1, o + 2, o + 1, o + 3, o + 2) }
		const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(p, 3)); g.setAttribute('uv', new T.Float32BufferAttribute(t, 2)); g.setAttribute('kind', new T.Float32BufferAttribute(k, 1)); g.setIndex(n); g.computeBoundingSphere(); return g }
	const geo = s => { const g = new T.BufferGeometry(); g.setAttribute('position', new T.BufferAttribute(s.p, 3)); g.setAttribute('normal', new T.BufferAttribute(s.n, 4, true)); g.setAttribute('uv', new T.BufferAttribute(s.t, 2)); g.setAttribute('l', new T.BufferAttribute(s.l, 4, true)); g.setAttribute('d', new T.BufferAttribute(s.d, 4, true)); if (s.c) g.setAttribute('c', new T.BufferAttribute(s.c, 3, true)); g.setIndex(new T.BufferAttribute(s.i, 1)); g.computeBoundingSphere(); return g }
	const quads = (list, up) => { // x, y, z, half wide, half deep, kind
		const p = [], t = [], k = [], i = []
		for (const [x, y, z, w, d, c] of list) { const n = p.length / 3; p.push(x - w, y, z - d, x + w, y, z - d, x - w, y, z + d, x + w, y, z + d); t.push(0, 0, 1, 0, 0, 1, 1, 1); k.push(c, c, c, c); i.push(n, n + 1, n + 2, n + 1, n + 3, n + 2) }
		const g = new T.BufferGeometry(); g.setAttribute('position', new T.Float32BufferAttribute(p, 3)); g.setAttribute('uv', new T.Float32BufferAttribute(t, 2)); g.setAttribute('kind', new T.Float32BufferAttribute(k, 1)); g.setIndex(i); g.computeBoundingSphere(); return g
	}
	const flicks = seed => { const t = U.time.value, n = R.noise(t * 1.3, seed) + .6 * R.noise(t * 11, seed + 9); return n > .42 ? .08 : n > .3 ? .55 : 1 }
	const add = m => {
		const g = new T.Group(), seed = m.px * 7.13 + m.pz * 3.77 + .5; g.position.set(m.px * 144, 0, m.pz * 144)
		const put = (geom, mat, order) => { const q = new T.Mesh(geom, mat); q.renderOrder = order || 0; if (mat.uniforms.flick) q.onBeforeRender = () => { mat.uniforms.flick.value = flicks(seed); mat.uniformsNeedUpdate = true }; g.add(q); return q }
		for (const k in m.sheets) put(geo(m.sheets[k]), LOOK[k], k === 'shade' ? 1 : 0)
		if (m.lamps.length) { put(quads(m.lamps), LAMP); const h = m.lamps.filter(l => l[5] === 1 || l[5] === 2).map(l => [l[0], l[1] - .03, l[2], 6, 5, l[5]]); if (h.length) put(quads(h), HALO, 2) }
		if (m.water) { const [a, b, c, d, y] = m.water; put(quads([[(a + c) / 2, y, (b + d) / 2, (c - a) / 2, (d - b) / 2, 0]]), WATER, 3) }
		for (const [x, y, z, w, , k] of m.lamps) if (k === 8) put(shaft(x, y, z, w), SHAFT, 4)
		g.updateMatrixWorld(true); g.traverse(o => { o.matrixAutoUpdate = false }); scene.add(g); pieces.set(m.px * 10 + m.pz, g)
	}
	const drop = k => { const g = pieces.get(k); scene.remove(g); g.traverse(o => { if (o.geometry) o.geometry.dispose() }); pieces.delete(k) }

	// Remainder: black all over.  Only the edges of him ever catch a little light
	let him, bones = new Float32Array(21 * 16)
	const skin = raw => {
		const dv = new DataView(raw), n = dv.getUint32(0, true), m = dv.getUint32(4, true), lo = [8, 12, 16].map(i => dv.getFloat32(i, true)), hi = [20, 24, 28].map(i => dv.getFloat32(i, true)); let at = 32
		const q = new Uint16Array(raw, at, n * 3), p = new Float32Array(n * 3); for (let i = 0; i < n * 3; i++) p[i] = lo[i % 3] + q[i] / 65535 * (hi[i % 3] - lo[i % 3]); at += n * 6; at += -(n * 6) & 3
		const g = new T.BufferGeometry(); g.setAttribute('position', new T.BufferAttribute(p, 3)); g.setAttribute('normal', new T.BufferAttribute(new Int8Array(raw, at, n * 4), 4, true)); at += n * 4
		g.setAttribute('j', new T.BufferAttribute(new Uint8Array(raw, at, n * 4), 4)); at += n * 4; g.setAttribute('b', new T.BufferAttribute(new Uint8Array(raw, at, n * 4), 4, true)); at += n * 4; g.setIndex(new T.BufferAttribute(new Uint16Array(raw, at, m * 3), 1))
		him = new T.Mesh(g, new T.ShaderMaterial({ uniforms: uni({ bones: { value: bones } }), vertexShader: 'attribute vec4 j, b; uniform mat4 bones[21]; varying vec3 n, w; void main() { mat4 m = bones[int(j.x)] * b.x + bones[int(j.y)] * b.y + bones[int(j.z)] * b.z + bones[int(j.w)] * b.w; vec4 p = m * vec4(position, 1.); w = p.xyz; n = mat3(m) * normal; gl_Position = projectionMatrix * viewMatrix * p; }',
			fragmentShader: COMMON + 'varying vec3 n, w; void main() { vec3 N = normalize(n), V = eye - w; float d = length(V); V /= d; float top = max(N.y, 0.), rim = pow(1. - max(dot(N, V), 0.), 4.); vec3 c = vec3(.0045) + vec3(.012, .011, .009) * top * lamps + vec3(.03, .027, .019) * rim * (.4 + .6 * top) + vec3(.02) * beam(w, N); gl_FragColor = vec4(show(c, d), 1.); }' }))
		him.frustumCulled = false; scene.add(him)
		foot = new T.Mesh(quads([[0, 0, 0, 1, 1, 0]]), flat('varying vec2 t; varying vec3 w; void main() { float r = length((t - .5) * 2.); gl_FragColor = vec4(0., 0., 0., .5 * pow(clamp(1. - r, 0., 1.), 1.3)); }', { off: -3 })); foot.renderOrder = 1; foot.frustumCulled = false; scene.add(foot)
	}
	let foot
	// wet footprints on the carpet: one dark shape each, under everything else that lies on the floor
	const PRINTS = 120, printed = new T.InstancedMesh(quads([[0, 0, 0, .5, .5, 0]]), new T.ShaderMaterial({ transparent: true, depthWrite: false, side: T.DoubleSide, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2,
		vertexShader: 'attribute float seen; varying vec2 t; varying float s; void main() { t = uv; s = seen; gl_Position = projectionMatrix * viewMatrix * instanceMatrix * vec4(position, 1.); }',
		fragmentShader: 'varying vec2 t; varying float s; float dab(vec2 c, vec2 r) { return smoothstep(1., .72, length((t - c) / r)); } void main() { float a = max(dab(vec2(.5, .33), vec2(.42, .31)), dab(vec2(.5, .82), vec2(.31, .16))); gl_FragColor = vec4(.022, .016, .006, .6 * sqrt(s) * a); }' }), PRINTS)
	const seen = new T.InstancedBufferAttribute(new Float32Array(PRINTS), 1); printed.geometry.setAttribute('seen', seen); printed.count = 0; printed.frustumCulled = false; printed.renderOrder = 1; scene.add(printed)
	const prints = (list, shows) => {
		printed.count = Math.min(PRINTS, list.length); const m = new T.Matrix4()
		for (let i = 0; i < printed.count; i++) { const p = list[i]; m.makeRotationY(p.yaw - p.side * .12).scale(new T.Vector3(.9, 1, 1.3)).setPosition(p.x, .03, p.z); printed.setMatrixAt(i, m); seen.array[i] = shows(p) }
		printed.instanceMatrix.needsUpdate = seen.needsUpdate = true
	}
	// every block of your own body
	const box = new T.BoxGeometry(1, 1, 1), bodies = new Map()
	const BODY = c => new T.ShaderMaterial({ uniforms: uni({ tint: { value: new T.Color(...c) } }), vertexShader: 'varying vec3 n, w, q; void main() { q = position; vec4 p = modelMatrix * vec4(position, 1.); w = p.xyz; n = normalize(mat3(modelMatrix) * (normal / vec3(dot(modelMatrix[0].xyz, modelMatrix[0].xyz), dot(modelMatrix[1].xyz, modelMatrix[1].xyz), dot(modelMatrix[2].xyz, modelMatrix[2].xyz)))); gl_Position = projectionMatrix * viewMatrix * p; }',
		fragmentShader: COMMON + 'uniform vec3 tint; varying vec3 n, w, q; void main() { vec3 tint = mix(tint, vec3(.42, .37, .32), step(.5, tint.b * 100. - floor(tint.b * 100.)) * step(q.y, -.27)); vec3 N = normalize(n); float d = distance(eye, w); vec3 e = .5 - abs(q); float edge = smoothstep(0., .03, min(max(e.x, e.y), min(max(e.y, e.z), max(e.x, e.z)))); vec3 c = tint * (amb * (.72 + .28 * N.y) + vec3(.62, .57, .45) * max(N.y, 0.) * lamps + vec3(.10, .09, .07) * max(N.z * .6 + N.x * .4, 0.)) * mix(.78, 1., edge); gl_FragColor = vec4(show(c, d), 1.); }' })
	// the flashlight (tools/things_shapes.py): turned on a lathe, pointing to -z
	const PROFILE = (() => { const p = [[0, -.62], [.13, -.62], [.175, -.58], [.19, -.53], [.19, -.43], [.165, -.415]]; for (let y = -.4; y < .3; y += .062) p.push([.165, y], [.178, y + .012], [.178, y + .034], [.165, y + .046]); return p.concat([[.165, .36], [.2, .39], [.2, .45], [.18, .47], [.18, .52], [.255, .7], [.29, .74], [.29, .8], [.275, .81], [.275, .845], [.29, .855], [.29, .95], [.27, .975], [.245, .975], [.235, .93]]) })()
	const TORCH = new T.LatheGeometry(PROFILE.map(p => new T.Vector2(...p)), 22).rotateX(-Math.PI / 2), METAL = new T.ShaderMaterial({ side: T.DoubleSide, uniforms: uni({}), vertexShader: 'varying vec3 n, w; void main() { vec4 p = modelMatrix * vec4(position, 1.); w = p.xyz; n = mat3(modelMatrix) * normal; gl_Position = projectionMatrix * viewMatrix * p; }', fragmentShader: COMMON + 'varying vec3 n, w; void main() { vec3 N = normalize(n), V = normalize(eye - w); if (dot(N, V) < 0.) N = -N; float s = pow(max(dot(reflect(-V, N), normalize(vec3(.2, 1., .1))), 0.), 24.); vec3 c = vec3(.014) * (amb * 2. + max(N.y, 0.) * lamps) + vec3(.35, .33, .27) * s * lamps; gl_FragColor = vec4(show(c, 1.), 1.); }' })
	const GLASS_ = new T.CircleGeometry(.235, 20).rotateY(Math.PI / 2)
	const SHINE = new T.ShaderMaterial({ uniforms: uni({}), side: T.DoubleSide, vertexShader: 'void main() { gl_Position = projectionMatrix * viewMatrix * modelMatrix * vec4(position, 1.); }', fragmentShader: 'void main() { gl_FragColor = vec4(1., .98, .92, 1.); }' })
	const SKIN = {}, colour = p => { const c = p.$Color || [.35, .35, .36], k = c.join(); return SKIN[k] || (SKIN[k] = BODY(c)) }
	const mat = new T.Matrix4(), size = new T.Vector3(), set = (m, c) => m.set(c.a, c.b, c.c, c.x, c.d, c.e, c.f, c.y, c.g, c.h, c.i, c.z, 0, 0, 0, 1)
	const showBodies = () => {
		for (const [p, m] of bodies) if (p.dead) { scene.remove(m); bodies.delete(p) }
		for (const model of workspace.kids) if (model.$Name === 'You' || model.$Name === 'Body') for (const p of model.kids) {
			if (!p.$Size) continue
			let m = bodies.get(p); if (!m) { m = new T.Mesh(box, colour(p)); m.matrixAutoUpdate = false; m.frustumCulled = false; bodies.set(p, m); scene.add(m) }
			m.visible = p.$LocalTransparencyModifier !== 1 && p.$Transparency !== 1; set(m.matrix, p.$CFrame); m.matrix.scale(size.set(p.$Size.$X, p.$Size.$Y, p.$Size.$Z))
		}
		let on = 0
		for (const t of workspace.kids) if (t.$Name === 'Torch') {
			const get = (p, g, k) => { let m = bodies.get(p); if (!m) { m = new T.Mesh(g, k); m.matrixAutoUpdate = false; m.frustumCulled = false; bodies.set(p, m); scene.add(m) } return m }
			set(get(t, TORCH, METAL).matrix, t.$CFrame)
			for (const p of t.kids) if (p.$Name === 'Glass') { const m = get(p, GLASS_, SHINE); m.visible = p.$Transparency !== 1; set(m.matrix, p.$CFrame) } else if (p.$Name === 'Beam') { const c = p.$CFrame; U.tp.value.set(c.x, c.y, c.z); U.td.value.set(-c.c, -c.f, -c.i); on = p.kids.some(l => l.$Enabled !== false) ? 1 : 0 }
		}
		U.ton.value = on
		for (const [p, m] of bodies) if (!p.up || p.up !== workspace && !p.up.up) { scene.remove(m); bodies.delete(p) }
	}
	return {
		gl, scene, cam, U, pieces, add, drop, skin, prints, pics, bones,
		pose(i, c) { const o = i * 16, b = bones; b[o] = c.a; b[o + 1] = c.d; b[o + 2] = c.g; b[o + 3] = 0; b[o + 4] = c.b; b[o + 5] = c.e; b[o + 6] = c.h; b[o + 7] = 0; b[o + 8] = c.c; b[o + 9] = c.f; b[o + 10] = c.i; b[o + 11] = 0; b[o + 12] = c.x; b[o + 13] = c.y; b[o + 14] = c.z; b[o + 15] = 1 },
		him(on, x, z) { if (!him) return; him.visible = foot.visible = on; foot.matrix.identity(); foot.position.set(x, .03, z); foot.scale.set(2.6, 1, 2.6) },
		size(w, h, q) { gl.setPixelRatio(q); gl.setSize(w, h, false); cam.aspect = w / h },
		frame(view, fov) { cam.fov = fov; cam.updateProjectionMatrix(); set(cam.matrixWorld, view); cam.matrixWorldInverse.copy(cam.matrixWorld).invert(); cam.matrixWorldAutoUpdate = false; U.eye.value.set(view.x, view.y, view.z); showBodies(); gl.setClearColor(new T.Color(...U.fog.value.toArray().map(v => v <= .0031308 ? v * 12.92 : 1.055 * v ** (1 / 2.4) - .055))); gl.render(scene, cam) },
	}
}
