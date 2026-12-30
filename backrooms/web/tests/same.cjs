// node web/tests/same.cjs OUTDIR : the same questions as same.luau
const fs = require('fs'), vm = require('vm'), path = require('path')
vm.runInThisContext(fs.readFileSync(path.join(__dirname, '../rt.js'), 'utf8') + '\n' + fs.readFileSync(process.argv[2] + '/game.js', 'utf8') + '\nObject.assign(globalThis, { load, R, lua })')
const [Rooms, Place, Pools, Kill, Beat, Look, Clip] = ['Rooms', 'Place', 'Pools', 'Kill', 'Beat', 'Look', 'Clip'].map(n => load('shared/' + n))
const say = (n, ...t) => { while (t.length && t[t.length - 1] === undefined) t.pop(); console.log(n + ' ' + t.map(v => typeof v === 'number' ? v.toFixed(4) : v === undefined ? 'nil' : v).join(' ')) }
let w = 0, p = 0, l = 0, sum = 0
for (let i = 0; i < 10; i++) for (let j = 0; j < 10; j++) { const q = Rooms.$at(i, j); w += R.len(q.$walls); p += R.len(q.$pillars); l += R.len(q.$lamps); for (const b of q.$walls.slice(1)) sum += b[1] * 3 + b[2] * 5 + b[3] * 7 + b[4] * 11; for (const b of q.$lamps.slice(1)) sum += b[1] * b[3] }
say('rooms', w, p, l, sum)
let c = 0, r = 0
for (let i = 0; i < 2000; i++) { const x = 100 + (i * 37) % 1000, z = 100 + (i * 91) % 1000; if (Place.$clear(x, z, x + i % 80, z + i % 53)) c++; r += Place.$reach(x, z, Math.cos(i), Math.sin(i), 300) }
say('looks', c, r)
let n = 0, s = 0
for (const pl of Pools.$plans.slice(1)) for (let i = 0; i < pl.$n / 24; i++) for (let j = 0; j < pl.$n / 24; j++) { const q = Pools.$solids(pl.$px + i, pl.$pz + j); n += R.len(q); for (const b of q.slice(1)) s += (b[1] || 0) * 3 + (b.$y1 || 0) }
say('pools', n, s)
for (const at of [[702, 703, 1.1], [301, 1002, -2], [1100, 400, 0.3]]) {
	const [x, z] = R.all(Place.$push(at[0], at[1], 3)), k = Kill.$plan(x, z, at[2], () => { })
	say('kill', k.$lx, k.$lz, k.$look, k.$gone, k.$again, k.$stomp, k.$done, k.$score)
	for (const u of [1, 2.5, 4, 6.5]) say('at', ...R.all(Kill.$at(k, u)))
}
for (let t = 0; t <= 3; t += 0.7) say('beat', Beat.$at('run', t), Beat.$covers('run', t, 0.016), Beat.$nextStop('prowl', t), Look.$at('halt', t, 5), Look.$at('walk', t, 8))
for (const name of ['run', 'walk', 'prowl', 'rest', 'halt', 'kill', 'drag']) {
	const out = [undefined]; Clip.$load(name); Clip.$mode(name, 0.77, Beat, out)
	let a = 0, b = 0
	for (let i = 1; i < out.length; i++) { const [x, y, z] = out[i].$ToOrientation(out[i]).v; a += x * i + y * 2 + z * 3; b += out[i].x + out[i].y * 2 + out[i].z * i }
	say('clip ' + name, a, b)
}
